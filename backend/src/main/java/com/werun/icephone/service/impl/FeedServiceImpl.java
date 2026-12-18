package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.common.member.MemberDepartment;
import com.werun.icephone.dto.feed.CommentDTO;
import com.werun.icephone.dto.feed.CreateCommentRequest;
import com.werun.icephone.dto.feed.CreatePostRequest;
import com.werun.icephone.dto.feed.PostDTO;
import com.werun.icephone.entity.CommentEntity;
import com.werun.icephone.entity.PostEntity;
import com.werun.icephone.entity.PostLikeEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.CommentMapper;
import com.werun.icephone.mapper.PostLikeMapper;
import com.werun.icephone.mapper.PostMapper;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.FeedService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.CollectionUtils;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class FeedServiceImpl implements FeedService {

    private final PostMapper postMapper;
    private final PostLikeMapper postLikeMapper;
    private final CommentMapper commentMapper;
    private final UserMapper userMapper;
    private final ObjectMapper objectMapper;

    @Value("${feed.pin.max-count:5}")
    private int maxPinnedCount;

    @Override
    public IPage<PostDTO> getPosts(int page, int size, String authorId, String currentUserId) {
        Page<PostEntity> pageParam = new Page<>(page, size);
        LambdaQueryWrapper<PostEntity> queryWrapper = new LambdaQueryWrapper<>();
        if (StringUtils.hasText(authorId)) {
            queryWrapper.eq(PostEntity::getAuthorId, authorId);
        }

        queryWrapper.orderByDesc(PostEntity::getIsPinned)
                .orderByDesc(PostEntity::getPinTime)
                .orderByDesc(PostEntity::getCreateTime)
                .orderByDesc(PostEntity::getId);

        IPage<PostEntity> entityPage = postMapper.selectPage(pageParam, queryWrapper);
        List<PostEntity> posts = entityPage.getRecords();

        Page<PostDTO> dtoPage = new Page<>(entityPage.getCurrent(), entityPage.getSize(), entityPage.getTotal());
        if (CollectionUtils.isEmpty(posts)) {
            dtoPage.setRecords(Collections.emptyList());
            return dtoPage;
        }

        // 批量查询发帖用户信息
        Set<String> authorIds = posts.stream().map(PostEntity::getAuthorId).collect(Collectors.toSet());
        List<UserEntity> authors = userMapper.selectBatchIds(authorIds);
        Map<String, UserEntity> authorMap = authors.stream()
                .collect(Collectors.toMap(UserEntity::getId, u -> u, (u1, u2) -> u1));

        // 批量查询当前用户的点赞状态
        Set<String> likedPostIds = new HashSet<>();
        if (StringUtils.hasText(currentUserId)) {
            Set<String> postIds = posts.stream().map(PostEntity::getId).collect(Collectors.toSet());
            List<PostLikeEntity> likes = postLikeMapper.selectList(
                    new LambdaQueryWrapper<PostLikeEntity>()
                            .eq(PostLikeEntity::getUserId, currentUserId)
                            .in(PostLikeEntity::getPostId, postIds)
            );
            likedPostIds = likes.stream().map(PostLikeEntity::getPostId).collect(Collectors.toSet());
        }

        final Set<String> finalLikedPostIds = likedPostIds;
        List<PostDTO> dtoList = posts.stream()
                .map(post -> convertToPostDTO(post, authorMap.get(post.getAuthorId()), finalLikedPostIds.contains(post.getId())))
                .collect(Collectors.toList());

        dtoPage.setRecords(dtoList);
        return dtoPage;
    }

    @Override
    public PostDTO getPostById(String postId, String currentUserId) {
        PostEntity post = postMapper.selectById(postId);
        if (post == null) {
            throw new BusinessException(404, "动态不存在或已被删除");
        }

        UserEntity author = userMapper.selectById(post.getAuthorId());
        boolean isLiked = false;
        if (StringUtils.hasText(currentUserId)) {
            Long count = postLikeMapper.selectCount(
                    new LambdaQueryWrapper<PostLikeEntity>()
                            .eq(PostLikeEntity::getPostId, postId)
                            .eq(PostLikeEntity::getUserId, currentUserId)
            );
            isLiked = count != null && count > 0;
        }

        return convertToPostDTO(post, author, isLiked);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public PostDTO createPost(String authorId, CreatePostRequest request) {
        UserEntity author = userMapper.selectById(authorId);
        if (author == null) {
            throw new BusinessException(404, "发布用户不存在");
        }

        String imagesJson = "[]";
        if (!CollectionUtils.isEmpty(request.getImages())) {
            try {
                imagesJson = objectMapper.writeValueAsString(request.getImages());
            } catch (Exception e) {
                log.error("图片列表 JSON 序列化失败", e);
                imagesJson = "[]";
            }
        }

        PostEntity post = PostEntity.builder()
                .id(UUID.randomUUID().toString())
                .authorId(authorId)
                .content(request.getContent().trim())
                .imagesJson(imagesJson)
                .isPinned(0)
                .likeCount(0)
                .commentCount(0)
                .build();

        postMapper.insert(post);

        // 重新查出自动生成的 create_time
        PostEntity savedPost = postMapper.selectById(post.getId());
        return convertToPostDTO(savedPost != null ? savedPost : post, author, false);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> toggleLike(String postId, String userId) {
        PostEntity post = postMapper.selectById(postId);
        if (post == null) {
            throw new BusinessException(404, "动态不存在或已被删除");
        }

        PostLikeEntity existLike = postLikeMapper.selectOne(
                new LambdaQueryWrapper<PostLikeEntity>()
                        .eq(PostLikeEntity::getPostId, postId)
                        .eq(PostLikeEntity::getUserId, userId)
        );

        boolean isLiked;
        if (existLike != null) {
            // 已点赞 -> 取消点赞
            postLikeMapper.deleteById(existLike.getId());
            postMapper.updateLikeCountAtomic(postId, -1);
            isLiked = false;
        } else {
            // 未点赞 -> 新增点赞
            PostLikeEntity newLike = PostLikeEntity.builder()
                    .id(UUID.randomUUID().toString())
                    .postId(postId)
                    .userId(userId)
                    .build();
            postLikeMapper.insert(newLike);
            postMapper.updateLikeCountAtomic(postId, 1);
            isLiked = true;
        }

        PostEntity latest = postMapper.selectById(postId);
        Map<String, Object> result = new HashMap<>();
        result.put("isLiked", isLiked);
        result.put("likeCount", latest != null ? latest.getLikeCount() : 0);
        return result;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public CommentDTO addComment(String postId, String authorId, CreateCommentRequest request) {
        PostEntity post = postMapper.selectById(postId);
        if (post == null) {
            throw new BusinessException(404, "动态不存在或已被删除");
        }

        UserEntity author = userMapper.selectById(authorId);
        if (author == null) {
            throw new BusinessException(404, "评论人不存在");
        }

        if (StringUtils.hasText(request.getParentId())) {
            CommentEntity parentComment = commentMapper.selectById(request.getParentId());
            if (parentComment == null || !postId.equals(parentComment.getPostId())) {
                throw new BusinessException(400, "指定的被回复评论不存在");
            }
        }

        CommentEntity comment = CommentEntity.builder()
                .id(UUID.randomUUID().toString())
                .postId(postId)
                .authorId(authorId)
                .content(request.getContent().trim())
                .parentId(StringUtils.hasText(request.getParentId()) ? request.getParentId() : null)
                .build();

        commentMapper.insert(comment);
        postMapper.updateCommentCountAtomic(postId, 1);

        CommentEntity saved = commentMapper.selectById(comment.getId());
        return convertToCommentDTO(saved != null ? saved : comment, author);
    }

    @Override
    public List<CommentDTO> getCommentsByPostId(String postId) {
        PostEntity post = postMapper.selectById(postId);
        if (post == null) {
            throw new BusinessException(404, "动态不存在或已被删除");
        }

        List<CommentEntity> comments = commentMapper.selectList(
                new LambdaQueryWrapper<CommentEntity>()
                        .eq(CommentEntity::getPostId, postId)
                        .orderByAsc(CommentEntity::getCreateTime)
        );

        if (CollectionUtils.isEmpty(comments)) {
            return Collections.emptyList();
        }

        Set<String> authorIds = comments.stream().map(CommentEntity::getAuthorId).collect(Collectors.toSet());
        List<UserEntity> authors = userMapper.selectBatchIds(authorIds);
        Map<String, UserEntity> authorMap = authors.stream()
                .collect(Collectors.toMap(UserEntity::getId, u -> u, (u1, u2) -> u1));

        return comments.stream()
                .map(cmt -> convertToCommentDTO(cmt, authorMap.get(cmt.getAuthorId())))
                .collect(Collectors.toList());
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public PostDTO pinPost(String postId, String currentUserId) {
        // 必须先拿锁再进行任何查询，避免 MySQL REPEATABLE READ 建立旧快照
        postMapper.lockPinGuard();
        requireTeacher(currentUserId, "仅教师具备置顶动态权限");

        PostEntity post = postMapper.selectById(postId);
        if (post == null) {
            throw new BusinessException(404, "动态不存在或已被删除");
        }

        // 重复置顶幂等：不刷新原置顶时间
        if (post.getIsPinned() != null && post.getIsPinned() == 1) {
            return getPostById(postId, currentUserId);
        }

        Long pinnedCount = postMapper.selectCount(
                new LambdaQueryWrapper<PostEntity>().eq(PostEntity::getIsPinned, 1)
        );
        if (pinnedCount != null && pinnedCount >= maxPinnedCount) {
            throw new BusinessException(400, "最多只能置顶 " + maxPinnedCount + " 条动态");
        }

        LocalDateTime now = LocalDateTime.now();
        postMapper.update(null, new LambdaUpdateWrapper<PostEntity>()
                .eq(PostEntity::getId, postId)
                .set(PostEntity::getIsPinned, 1)
                .set(PostEntity::getPinTime, now)
                .set(PostEntity::getPinnedBy, currentUserId));

        return getPostById(postId, currentUserId);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public PostDTO unpinPost(String postId, String currentUserId) {
        // 必须先拿锁再进行任何查询
        postMapper.lockPinGuard();
        requireTeacher(currentUserId, "仅教师具备取消置顶动态权限");

        PostEntity post = postMapper.selectById(postId);
        if (post == null) {
            throw new BusinessException(404, "动态不存在或已被删除");
        }

        // 重复取消置顶幂等
        if (post.getIsPinned() == null || post.getIsPinned() == 0) {
            return getPostById(postId, currentUserId);
        }

        postMapper.update(null, new LambdaUpdateWrapper<PostEntity>()
                .eq(PostEntity::getId, postId)
                .set(PostEntity::getIsPinned, 0)
                .set(PostEntity::getPinTime, null)
                .set(PostEntity::getPinnedBy, null));

        return getPostById(postId, currentUserId);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void deletePost(String postId, String currentUserId) {
        postMapper.lockPinGuard();
        UserEntity currentUser = requireTeacher(currentUserId, "仅教师具备删除动态权限");

        PostEntity post = postMapper.selectById(postId);
        if (post == null) {
            return;
        }

        // 级联清理评论与点赞记录
        commentMapper.delete(new LambdaQueryWrapper<CommentEntity>().eq(CommentEntity::getPostId, postId));
        postLikeMapper.delete(new LambdaQueryWrapper<PostLikeEntity>().eq(PostLikeEntity::getPostId, postId));
        postMapper.deleteById(postId);
        log.info("教师 [{}] 删除了动态 [{}] 及其关联的全部点赞与评论记录", currentUser.getName(), postId);
    }

    private UserEntity requireTeacher(String userId, String errorMessage) {
        UserEntity user = userMapper.selectById(userId);
        if (user == null || !"TEACHER".equalsIgnoreCase(user.getRole())) {
            throw new BusinessException(403, errorMessage);
        }
        return user;
    }

    private PostDTO convertToPostDTO(PostEntity post, UserEntity author, boolean isLiked) {
        List<String> images = new ArrayList<>();
        if (StringUtils.hasText(post.getImagesJson())) {
            try {
                images = objectMapper.readValue(post.getImagesJson(), new TypeReference<List<String>>() {});
            } catch (Exception e) {
                log.warn("解析动态图片 JSON 失败, id={}", post.getId(), e);
            }
        }

        String department = "未知部门";
        String authorName = "未知用户";
        Integer authorGender = 1;
        String authorRole = "STUDENT";

        if (author != null) {
            authorName = author.getName();
            authorGender = author.getGender();
            authorRole = author.getRole();
            department = MemberDepartment.display(authorRole, author.getOrganization());
        }

        return PostDTO.builder()
                .id(post.getId())
                .authorId(post.getAuthorId())
                .authorName(authorName)
                .authorGender(authorGender)
                .authorRole(authorRole)
                .authorDepartmentLead(author != null && Boolean.TRUE.equals(author.getDepartmentLead()))
                .department(department)
                .content(post.getContent())
                .images(images)
                .isPinned(post.getIsPinned() != null && post.getIsPinned() == 1)
                .pinnedAt(post.getPinTime())
                .likeCount(post.getLikeCount() != null ? post.getLikeCount() : 0)
                .isLiked(isLiked)
                .commentCount(post.getCommentCount() != null ? post.getCommentCount() : 0)
                .createdAt(post.getCreateTime())
                .build();
    }

    private CommentDTO convertToCommentDTO(CommentEntity comment, UserEntity author) {
        String userName = "未知用户";
        Integer userGender = 1;
        String userRole = "学生";

        if (author != null) {
            userName = author.getName();
            userGender = author.getGender();
            if ("TEACHER".equalsIgnoreCase(author.getRole())) {
                userRole = MemberDepartment.STAFF_LABEL;
            } else if (Boolean.TRUE.equals(author.getDepartmentLead())) {
                userRole = "部门负责人";
            }
        }

        return CommentDTO.builder()
                .id(comment.getId())
                .postId(comment.getPostId())
                .userId(comment.getAuthorId())
                .userName(userName)
                .userGender(userGender)
                .userRole(userRole)
                .content(comment.getContent())
                .parentId(comment.getParentId())
                .createdAt(comment.getCreateTime())
                .build();
    }
}

package com.werun.icephone.service;

import com.baomidou.mybatisplus.core.metadata.IPage;
import com.werun.icephone.dto.feed.CommentDTO;
import com.werun.icephone.dto.feed.CreateCommentRequest;
import com.werun.icephone.dto.feed.CreatePostRequest;
import com.werun.icephone.dto.feed.PostDTO;

import java.util.List;
import java.util.Map;

/**
 * 组织动态社区服务接口
 */
public interface FeedService {

    /**
     * 分页查询动态列表 (支持按作者过滤，按时间倒序)
     */
    IPage<PostDTO> getPosts(int page, int size, String authorId, String currentUserId);

    /**
     * 查询指定动态详情
     */
    PostDTO getPostById(String postId, String currentUserId);

    /**
     * 发布新动态
     */
    PostDTO createPost(String authorId, CreatePostRequest request);

    /**
     * 切换点赞状态 (点赞/取消点赞原子切换)
     * 返回 map: {"isLiked": boolean, "likeCount": int}
     */
    Map<String, Object> toggleLike(String postId, String userId);

    /**
     * 发表评论
     */
    CommentDTO addComment(String postId, String authorId, CreateCommentRequest request);

    /**
     * 获取指定动态的评论列表
     */
    List<CommentDTO> getCommentsByPostId(String postId);

    /**
     * 教师置顶动态
     */
    PostDTO pinPost(String postId, String currentUserId);

    /**
     * 教师取消置顶动态
     */
    PostDTO unpinPost(String postId, String currentUserId);

    /**
     * 教师端专属删帖功能 (级联清理动态、点赞与评论)
     */
    void deletePost(String postId, String currentUserId);
}

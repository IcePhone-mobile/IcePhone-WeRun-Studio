package com.werun.icephone.service;

import com.baomidou.mybatisplus.core.metadata.IPage;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.feed.CommentDTO;
import com.werun.icephone.dto.feed.CreateCommentRequest;
import com.werun.icephone.dto.feed.CreatePostRequest;
import com.werun.icephone.dto.feed.PostDTO;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class FeedServiceTest {

    @Autowired
    private FeedService feedService;

    @Test
    @DisplayName("分页查询动态广场流：按时间倒序返回，正确聚合作者与当前用户点赞状态")
    void testGetPosts() {
        // 当前用户为李云泽 (u_student_1)，种子数据中对 post_1 和 post_4 已点赞
        IPage<PostDTO> page = feedService.getPosts(1, 10, null, "u_student_1");
        assertNotNull(page);
        assertTrue(page.getTotal() >= 4);

        List<PostDTO> records = page.getRecords();
        assertFalse(records.isEmpty());

        PostDTO post1 = records.stream()
                .filter(p -> "post_1".equals(p.getId()))
                .findFirst()
                .orElse(null);

        assertNotNull(post1);
        assertEquals("李云泽", post1.getAuthorName());
        assertEquals("WeRun · 前端", post1.getDepartment());
        assertTrue(post1.getIsLiked(), "李云泽应已点赞 post_1");
        assertEquals(2, post1.getImages().size());
        assertEquals(16, post1.getLikeCount());
        assertEquals(2, post1.getCommentCount());
    }

    @Test
    @DisplayName("发布动态：成功持久化图文动态，初始点赞与评论计数为 0")
    void testCreatePost() {
        CreatePostRequest request = CreatePostRequest.builder()
                .content("【单元测试动态】这是由自动化测试生成的动态内容。")
                .images(List.of("https://example.com/test1.png", "https://example.com/test2.png"))
                .build();

        PostDTO created = feedService.createPost("u_student_2", request);
        assertNotNull(created.getId());
        assertEquals("苏晓月", created.getAuthorName());
        assertEquals("WeRun · 后端", created.getDepartment());
        assertEquals(2, created.getImages().size());
        assertEquals(0, created.getLikeCount());
        assertEquals(0, created.getCommentCount());
        assertFalse(created.getIsLiked());

        // 重新读取该动态验证持久化
        PostDTO fetched = feedService.getPostById(created.getId(), "u_student_2");
        assertNotNull(fetched);
        assertEquals(created.getContent(), fetched.getContent());
    }

    @Test
    @DisplayName("点赞与取消点赞：原子切换点赞状态并准确维护点赞计数")
    void testToggleLike() {
        // 苏晓月 (u_student_2) 初始未对 post_1 点赞
        Map<String, Object> likeResult = feedService.toggleLike("post_1", "u_student_2");
        assertTrue((Boolean) likeResult.get("isLiked"));
        assertEquals(17, likeResult.get("likeCount"));

        // 验证详情中的 isLiked
        PostDTO detail = feedService.getPostById("post_1", "u_student_2");
        assertTrue(detail.getIsLiked());
        assertEquals(17, detail.getLikeCount());

        // 再次调用即为取消点赞
        Map<String, Object> unlikeResult = feedService.toggleLike("post_1", "u_student_2");
        assertFalse((Boolean) unlikeResult.get("isLiked"));
        assertEquals(16, unlikeResult.get("likeCount"));
    }

    @Test
    @DisplayName("发表评论与获取评论列表：原子递增评论数并正确装配评论人信息")
    void testAddCommentAndGetComments() {
        CreateCommentRequest request = CreateCommentRequest.builder()
                .content("测试评论：架构设计非常棒！")
                .build();

        CommentDTO commentDTO = feedService.addComment("post_2", "u_student_1", request);
        assertNotNull(commentDTO.getId());
        assertEquals("post_2", commentDTO.getPostId());
        assertEquals("李云泽", commentDTO.getUserName());
        assertEquals("学生", commentDTO.getUserRole());

        // 获取评论列表验证
        List<CommentDTO> comments = feedService.getCommentsByPostId("post_2");
        assertNotNull(comments);
        assertTrue(comments.stream().anyMatch(c -> c.getId().equals(commentDTO.getId())));

        // 验证动态的 commentCount 是否递增
        PostDTO post = feedService.getPostById("post_2", "u_student_1");
        assertEquals(2, post.getCommentCount());
    }

    @Test
    @DisplayName("教师专属删帖权限：教师有权删除动态并级联清理评论与点赞")
    void testTeacherDeletePost() {
        // 周明辉 (u_teacher_1) 为教师
        feedService.deletePost("post_3", "u_teacher_1");

        // 删除后再查应该抛出 404
        assertThrows(BusinessException.class, () -> feedService.getPostById("post_3", "u_teacher_1"));
    }

    @Test
    @DisplayName("学生越权删帖拦截：非教师角色尝试删除动态时直接拦截并抛出 403")
    void testStudentDeletePostForbidden() {
        // 李云泽 (u_student_1) 为学生
        BusinessException ex = assertThrows(BusinessException.class, () ->
                feedService.deletePost("post_1", "u_student_1")
        );
        assertEquals(403, ex.getCode());
        assertEquals("仅教师具备删除动态权限", ex.getMessage());
    }
}

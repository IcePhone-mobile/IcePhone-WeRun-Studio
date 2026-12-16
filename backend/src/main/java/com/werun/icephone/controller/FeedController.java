package com.werun.icephone.controller;

import com.baomidou.mybatisplus.core.metadata.IPage;
import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.feed.CommentDTO;
import com.werun.icephone.dto.feed.CreateCommentRequest;
import com.werun.icephone.dto.feed.CreatePostRequest;
import com.werun.icephone.dto.feed.PostDTO;
import com.werun.icephone.service.FeedService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@Tag(name = "组织动态社区模块", description = "动态广场流、图文发布、点赞与多级评论、教师删帖与置顶管控")
@RestController
@RequestMapping("/api/feed")
@RequiredArgsConstructor
public class FeedController {

    private final FeedService feedService;

    @Operation(summary = "分页获取动态列表 (广场流 / 成员专属动态流)")
    @GetMapping("/posts")
    public Result<IPage<PostDTO>> getPosts(
            @RequestParam(value = "page", defaultValue = "1") int page,
            @RequestParam(value = "size", defaultValue = "20") int size,
            @RequestParam(value = "authorId", required = false) String authorId
    ) {
        String currentUserId = UserContext.getUserId();
        IPage<PostDTO> postPage = feedService.getPosts(page, size, authorId, currentUserId);
        return Result.success(postPage);
    }

    @Operation(summary = "获取指定动态详情")
    @GetMapping("/posts/{id}")
    public Result<PostDTO> getPostById(@PathVariable("id") String id) {
        String currentUserId = UserContext.getUserId();
        PostDTO post = feedService.getPostById(id, currentUserId);
        return Result.success(post);
    }

    @Operation(summary = "发布组织动态 (支持图文)")
    @PostMapping("/posts")
    public Result<PostDTO> createPost(@Valid @RequestBody CreatePostRequest request) {
        String currentUserId = UserContext.getUserId();
        PostDTO created = feedService.createPost(currentUserId, request);
        return Result.success(created, "动态发布成功");
    }

    @Operation(summary = "点赞 / 取消点赞 (原子切换)")
    @PostMapping("/posts/{id}/like")
    public Result<Map<String, Object>> toggleLike(@PathVariable("id") String id) {
        String currentUserId = UserContext.getUserId();
        Map<String, Object> likeState = feedService.toggleLike(id, currentUserId);
        return Result.success(likeState);
    }

    @Operation(summary = "对动态发表评论 (支持二级回复)")
    @PostMapping("/posts/{id}/comments")
    public Result<CommentDTO> addComment(
            @PathVariable("id") String id,
            @Valid @RequestBody CreateCommentRequest request
    ) {
        String currentUserId = UserContext.getUserId();
        CommentDTO comment = feedService.addComment(id, currentUserId, request);
        return Result.success(comment, "评论发表成功");
    }

    @Operation(summary = "获取指定动态的全部评论列表")
    @GetMapping("/posts/{id}/comments")
    public Result<List<CommentDTO>> getComments(@PathVariable("id") String id) {
        List<CommentDTO> comments = feedService.getCommentsByPostId(id);
        return Result.success(comments);
    }

    @Operation(summary = "置顶动态 (仅教师具备权限，重复操作幂等)")
    @PostMapping("/posts/{id}/pin")
    public Result<PostDTO> pinPost(@PathVariable("id") String id) {
        String currentUserId = UserContext.getUserId();
        PostDTO post = feedService.pinPost(id, currentUserId);
        return Result.success(post, "动态置顶成功");
    }

    @Operation(summary = "取消置顶动态 (仅教师具备权限，重复操作幂等)")
    @DeleteMapping("/posts/{id}/pin")
    public Result<PostDTO> unpinPost(@PathVariable("id") String id) {
        String currentUserId = UserContext.getUserId();
        PostDTO post = feedService.unpinPost(id, currentUserId);
        return Result.success(post, "动态取消置顶成功");
    }

    @Operation(summary = "删除动态 (仅教师具备权限，级联清理点赞与评论)")
    @DeleteMapping("/posts/{id}")
    public Result<Void> deletePost(@PathVariable("id") String id) {
        String currentUserId = UserContext.getUserId();
        feedService.deletePost(id, currentUserId);
        return Result.success(null, "动态删除成功");
    }
}

package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.todo.TodoViews;
import com.werun.icephone.service.TodoService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "统一待办模块", description = "服务端按权限聚合任务与会议的待处理事项和已处理历史")
@RestController
@RequestMapping("/api/todos")
@RequiredArgsConstructor
public class TodoController {

    private final TodoService todoService;

    @Operation(summary = "获取当前用户的统一待办", description = "status 支持 pending（默认）或 done；order 支持 soon（升序）或 recent（降序）。本人负责的所有进行中任务均纳入待办；已处理记录从任务事件与会议日志推导，并标记是否仍可打开详情。")
    @GetMapping
    public Result<TodoViews.TodoSummaryView> getTodos(
            @RequestParam(value = "status", required = false, defaultValue = "pending") String status,
            @RequestParam(value = "order", required = false) String order) {
        return Result.success(todoService.getTodos(UserContext.getUserId(), status, order));
    }
}

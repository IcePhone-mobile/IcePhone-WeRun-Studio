package com.werun.icephone.service;

import com.werun.icephone.dto.todo.TodoViews;

public interface TodoService {

    /**
     * 查询当前登录用户的统一待办与已处理记录。
     *
     * @param actorId 当前登录用户 ID（来自 UserContext）
     * @param status  pending（默认）或 done
     * @param order   soon（升序）或 recent（降序）；为空时 pending 默认 soon，done 默认 recent
     */
    TodoViews.TodoSummaryView getTodos(String actorId, String status, String order);
}

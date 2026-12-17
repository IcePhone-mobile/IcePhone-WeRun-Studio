package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.FieldFill;
import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 组织动态实体类
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("feed_post")
public class PostEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    /**
     * 发帖人用户 ID
     */
    private String authorId;

    /**
     * 动态文字内容
     */
    private String content;

    /**
     * 图片列表 JSON 串，如 ["url1", "url2"]
     */
    private String imagesJson;

    /**
     * 点赞数统计
     */
    private Integer likeCount;

    /**
     * 评论数统计
     */
    private Integer commentCount;

    /**
     * 是否置顶: 0=普通, 1=置顶
     */
    private Integer isPinned;

    /**
     * 置顶时间
     */
    private LocalDateTime pinTime;

    /**
     * 执行置顶操作的教师用户 ID
     */
    private String pinnedBy;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;

    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;
}

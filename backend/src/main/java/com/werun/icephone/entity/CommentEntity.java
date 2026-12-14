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
 * 动态评论实体类
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("feed_comment")
public class CommentEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    /**
     * 关联动态 ID
     */
    private String postId;

    /**
     * 评论发布者用户 ID
     */
    private String authorId;

    /**
     * 评论文本内容
     */
    private String content;

    /**
     * 父级评论 ID (支持二级/多级回复，根评论为 null)
     */
    private String parentId;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;
}

package com.werun.icephone.dto.feed;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CommentDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String id;
    private String postId;
    private String userId;
    private String userName;
    private Integer userGender;
    private String userRole;
    private String content;
    private String parentId;
    private LocalDateTime createdAt;
}

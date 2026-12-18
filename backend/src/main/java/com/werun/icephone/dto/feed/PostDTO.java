package com.werun.icephone.dto.feed;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class PostDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String id;
    private String authorId;
    private String authorName;
    private Integer authorGender;
    private String authorRole;
    private boolean authorDepartmentLead;
    private String department;
    private String content;
    private List<String> images;
    private Integer likeCount;
    private Boolean isLiked;
    private Integer commentCount;
    private Boolean isPinned;
    private LocalDateTime pinnedAt;
    private LocalDateTime createdAt;
}

package com.werun.icephone.dto.feed;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CreatePostRequest implements Serializable {

    private static final long serialVersionUID = 1L;

    @NotBlank(message = "动态内容不能为空")
    @Size(max = 2000, message = "动态内容最多支持 2000 个字符")
    private String content;

    private List<String> images;
}

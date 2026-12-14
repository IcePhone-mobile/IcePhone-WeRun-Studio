package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.exception.BusinessException;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.UUID;

@Slf4j
@Tag(name = "文件上传接口", description = "IM 图片与文件上传")
@RestController
@RequestMapping("/api/chat")
public class FileUploadController {

    private static final String UPLOAD_DIR = "uploads";

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class FileUploadResponse {
        private String url;
        private String fileName;
        private Long fileSize;
    }

    @Operation(summary = "上传聊天图片或文件")
    @PostMapping("/upload")
    public Result<FileUploadResponse> uploadFile(@RequestParam("file") MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException(400, "上传文件不能为空");
        }

        try {
            Path uploadPath = Paths.get(UPLOAD_DIR).toAbsolutePath().normalize();
            if (!Files.exists(uploadPath)) {
                Files.createDirectories(uploadPath);
            }

            String originalName = file.getOriginalFilename();
            if (originalName == null || originalName.trim().isEmpty()) {
                originalName = "file_" + System.currentTimeMillis();
            }

            String extension = "";
            int dotIndex = originalName.lastIndexOf('.');
            if (dotIndex >= 0) {
                extension = originalName.substring(dotIndex);
            }

            String safeName = UUID.randomUUID().toString().replace("-", "") + extension;
            Path targetPath = uploadPath.resolve(safeName);
            try (var inputStream = file.getInputStream()) {
                Files.copy(inputStream, targetPath, StandardCopyOption.REPLACE_EXISTING);
            }

            String fileUrl = "/uploads/" + safeName;
            log.info("聊天文件上传成功: originalName={}, safeName={}, size={}",
                    originalName, safeName, file.getSize());

            return Result.success(FileUploadResponse.builder()
                    .url(fileUrl)
                    .fileName(originalName)
                    .fileSize(file.getSize())
                    .build());
        } catch (IOException e) {
            log.error("文件上传保存失败: err={}", e.getMessage());
            throw new BusinessException(500, "文件保存失败: " + e.getMessage());
        }
    }
}

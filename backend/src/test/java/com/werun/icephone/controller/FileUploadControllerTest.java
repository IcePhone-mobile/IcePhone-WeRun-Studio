package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.exception.BusinessException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class FileUploadControllerTest {

    private final FileUploadController controller = new FileUploadController();

    @Test
    @DisplayName("拒绝 html、svg、js 等危险或不支持的扩展名")
    void rejectsDangerousExtensions() {
        for (String name : new String[]{"xss.html", "payload.svg", "script.js", "shell.sh", "noext"}) {
            MockMultipartFile file = new MockMultipartFile(
                    "file", name, "application/octet-stream", "test".getBytes(StandardCharsets.UTF_8));
            BusinessException ex = assertThrows(BusinessException.class, () -> controller.uploadFile(file));
            assertEquals(400, ex.getCode());
        }
    }

    @Test
    @DisplayName("允许常见图片/文档上传并剥离路径穿越前缀")
    void allowsSafeFileAndStripsTraversalPrefix() throws Exception {
        MockMultipartFile file = new MockMultipartFile(
                "file", "../../folder/demo.PNG", "image/png", new byte[]{1, 2, 3, 4});
        Result<FileUploadController.FileUploadResponse> result = controller.uploadFile(file);
        assertEquals(200, result.getCode());
        assertNotNull(result.getData());
        assertEquals("demo.PNG", result.getData().getFileName());
        assertTrue(result.getData().getUrl().matches("/uploads/[0-9a-f]{32}\\.png"));

        String savedName = result.getData().getUrl().substring("/uploads/".length());
        Path savedPath = Paths.get("uploads").toAbsolutePath().normalize().resolve(savedName);
        try {
            assertTrue(Files.exists(savedPath));
        } finally {
            Files.deleteIfExists(savedPath);
        }
    }
}

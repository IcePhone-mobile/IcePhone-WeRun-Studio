package com.werun.icephone;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

@EnableScheduling
@SpringBootApplication
@MapperScan("com.werun.icephone.mapper")
public class IcePhoneApplication {

    public static void main(String[] args) {
        SpringApplication.run(IcePhoneApplication.class, args);
    }
}

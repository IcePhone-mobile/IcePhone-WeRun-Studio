package com.werun.icephone.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.entity.PostEntity;
import com.werun.icephone.mapper.PostMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;

import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest(properties = "feed.pin.max-count=1")
@ActiveProfiles("test")
class FeedPinConcurrencyTest {

    @Autowired
    private FeedService feedService;

    @Autowired
    private PostMapper postMapper;

    private void resetPinState() {
        postMapper.update(null, new LambdaUpdateWrapper<PostEntity>()
                .set(PostEntity::getIsPinned, 0)
                .set(PostEntity::getPinTime, null)
                .set(PostEntity::getPinnedBy, null));
    }

    @BeforeEach
    void before() {
        resetPinState();
    }

    @AfterEach
    void after() {
        resetPinState();
    }

    private boolean pinAfterSignal(CountDownLatch start, String postId) throws InterruptedException {
        start.await();
        try {
            feedService.pinPost(postId, "u_teacher_1");
            return true;
        } catch (BusinessException e) {
            return false;
        }
    }

    @Test
    void concurrentPinCannotExceedLimit() throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<Boolean> first = pool.submit(() -> pinAfterSignal(start, "post_4"));
            Future<Boolean> second = pool.submit(() -> pinAfterSignal(start, "post_3"));
            start.countDown();

            boolean firstResult = first.get(15, TimeUnit.SECONDS);
            boolean secondResult = second.get(15, TimeUnit.SECONDS);

            assertTrue(firstResult ^ secondResult, "并发置顶只能有一个成功");
            Long pinnedCount = postMapper.selectCount(
                    new LambdaQueryWrapper<PostEntity>().eq(PostEntity::getIsPinned, 1));
            assertEquals(1L, pinnedCount);
        } finally {
            pool.shutdownNow();
        }
    }
}
package com.werun.icephone.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.werun.icephone.entity.PostEntity;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;

@Mapper
public interface PostMapper extends BaseMapper<PostEntity> {

    /**
     * 原子增减点赞数
     */
    @Update("UPDATE feed_post SET like_count = CASE WHEN like_count + #{delta} < 0 THEN 0 ELSE like_count + #{delta} END WHERE id = #{id}")
    int updateLikeCountAtomic(@Param("id") String id, @Param("delta") int delta);

    /**
     * 原子增减评论数
     */
    @Update("UPDATE feed_post SET comment_count = CASE WHEN comment_count + #{delta} < 0 THEN 0 ELSE comment_count + #{delta} END WHERE id = #{id}")
    int updateCommentCountAtomic(@Param("id") String id, @Param("delta") int delta);

    /**
     * 锁定全局置顶互斥行，串行化置顶、取消置顶和删除置顶动态的事务
     */
    @Select("SELECT id FROM feed_pin_guard WHERE id = 1 FOR UPDATE")
    Integer lockPinGuard();
}

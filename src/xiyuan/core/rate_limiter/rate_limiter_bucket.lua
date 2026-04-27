--[[
    Rate Limiter Module - Token Bucket Implementation
    频率限制模块 - 令牌桶实现
    Part of rate_limiter module split
]]
-- ============================================================================
-- Dependencies / 依赖
-- ============================================================================
local base = require("xiyuan.core.rate_limiter.rate_limiter_base")
local state = base.state
local config = base.config
local get_time = base.get_time
local make_counter_key = base.make_counter_key

-- ============================================================================
-- Token Bucket Implementation / 令牌桶实现
-- ============================================================================
--[[
    Create or get a token bucket
    创建或获取令牌桶
    @param bucket_key string Bucket key / 桶键
    @param capacity number Bucket capacity / 桶容量
    @param refill_rate number Refill rate (tokens per second) / 补充速率
    @return table Token bucket / 令牌桶
]]
local function get_or_create_bucket(bucket_key, capacity, refill_rate)
    if not state.token_buckets[bucket_key] then
        state.token_buckets[bucket_key] = {
            tokens = config.token_bucket and config.token_bucket.initial_tokens or 100,
            capacity = capacity,
            refill_rate = refill_rate,
            last_update = get_time()
        }
    end
    return state.token_buckets[bucket_key]
end
--[[
    Refill tokens in bucket based on time elapsed
    根据时间流逝补充桶中的令牌
    @param bucket table Token bucket / 令牌桶
    @return number Current token count / 当前令牌数
]]
local function refill_bucket(bucket)
    local now = get_time()
    local elapsed = now - bucket.last_update

    if elapsed > 0 then
        local new_tokens = elapsed * bucket.refill_rate
        bucket.tokens = math.min(bucket.capacity, bucket.tokens + new_tokens)
        bucket.last_update = now
    end

    return bucket.tokens
end
--[[
    Consume tokens from bucket
    从桶中消费令牌
    @param bucket_key string Bucket key / 桶键
    @param tokens_to_consume number Tokens to consume / 要消费的令牌数
    @return boolean Can consume / 是否可以消费
    @return number Remaining tokens / 剩余令牌数
]]
local function consume_tokens(bucket_key, tokens_to_consume)
    local bucket = state.token_buckets[bucket_key]
    if not bucket then
        return false, 0
    end

    refill_bucket(bucket)

    if bucket.tokens >= tokens_to_consume then
        bucket.tokens = bucket.tokens - tokens_to_consume
        return true, bucket.tokens
    else
        return false, bucket.tokens
    end
end
-- ============================================================================
-- Counter Functions / 计数器函数
-- ============================================================================
--[[
    Check and increment counter
    检查并增加计数器
    @param window_type string Window type / 窗口类型
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @param limit number Maximum count / 最大计数
    @return boolean, number Within limit, current count / 是否在限制内, 当前计数
]]
local function check_and_increment_counter(window_type, limit_type, identifier, limit)
    local counter_key = make_counter_key(window_type, limit_type, identifier)
    local window_start = base.get_window_start(window_type)

    local counter_type = window_type == base.WindowType.MINUTE and "minute" or
                         window_type == base.WindowType.HOUR and "hour" or "day"
    local counter = state.counters[counter_type]

    if not counter[counter_key] or counter[counter_key].window_start < window_start then
        counter[counter_key] = {
            count = 0,
            window_start = window_start
        }
    end

    local current_count = counter[counter_key].count + 1
    counter[counter_key].count = current_count

    if current_count > limit then
        return false, current_count
    end
    return true, current_count
end
--[[
    Get current count for a counter
    获取计数器的当前计数
    @param window_type string Window type / 窗口类型
    @param limit_type string Limit type / 限制类型
    @param identifier string Entity identifier / 实体标识符
    @return number Current count / 当前计数
]]
local function get_counter_count(window_type, limit_type, identifier)
    local counter_key = make_counter_key(window_type, limit_type, identifier)
    local window_start = base.get_window_start(window_type)

    local counter_type = window_type == base.WindowType.MINUTE and "minute" or
                         window_type == base.WindowType.HOUR and "hour" or "day"
    local counter = state.counters[counter_type]

    if not counter[counter_key] or counter[counter_key].window_start < window_start then
        return 0
    end

    return counter[counter_key].count
end

-- ============================================================================
-- Return exports / 导出
-- ============================================================================
return {
    get_or_create_bucket = get_or_create_bucket,
    refill_bucket = refill_bucket,
    consume_tokens = consume_tokens,
    check_and_increment_counter = check_and_increment_counter,
    get_counter_count = get_counter_count
}

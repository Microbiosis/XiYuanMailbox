--[[
    智能解析模块 / Smart Parse Module

    解析账单信息并设置到期提醒；识别快递单号等关键信息
    Parse billing information and set expiration reminders; identify tracking numbers and key info

    @module xiyuan.lib.smart_parse
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 解析类型 / Parse Types
--------------------------------------------------------------------------------

_M.TYPE = {
    BILL = "bill",                 -- 账单 / Bill
    EXPRESS = "express",           -- 快递 / Express
    ORDER = "order",               -- 订单 / Order
    FLIGHT = "flight",             -- 机票 / Flight
    HOTEL = "hotel",              -- 酒店 / Hotel
    MEETING = "meeting",           -- 会议 / Meeting
    ACCOUNT = "account",          -- 账号 / Account
    OTHER = "other"                -- 其他 / Other
}

--------------------------------------------------------------------------------
-- 解析模式配置 / Parse Pattern Configuration
--------------------------------------------------------------------------------

-- 账单相关模式 / Bill-related patterns
local bill_patterns = {
    keywords = {
        "账单", "账单号", "应还金额", "还款日期", "到期日", "账单日",
        "bill", "invoice", "amount due", "payment due", "due date",
        "信用卡", "还款", "最低还款", "逾期"
    },
    patterns = {
        "账单日[：:]%s*(%d+月%d+日)",
        "还款日[：:]%s*(%d+月%d+日)",
        "应还金额[：:]%s*¥?([%d%.]+)",
        "到期还款[：:]%s*¥?([%d%.]+)",
        "应付金额[：:]%s*¥?([%d%.]+)",
        "invoice[%s#]*(%d+)",
        "amount[%s:]*[$¥]?([%d%.]+)",
        "due[%s:]*(%d+/%d+/%d+)"
    }
}

-- 快递相关模式 / Express-related patterns
local express_patterns = {
    keywords = {
        "快递", "运单号", "单号", "物流", "已发货", "配送",
        "tracking", "shipped", "delivery", "parcel", "package",
        "顺丰", "圆通", "中通", "申通", "韵达", "EMS", "UPS", "DHL", "FedEx"
    },
    patterns = {
        -- 国内快递单号 (10-15位数字) / Domestic tracking (10-15 digits)
        "(1[3-9]%d%d%d%d%d%d%d%d%d%d)",
        -- EMS (字母开头) / EMS (letter prefix)
        "([A-Z]%d{9}[A-Z]{2})",
        -- 顺丰 / SF Express
        "SF(%d{12})",
        -- 圆通 / YTO
        "(YT%d{13})",
        -- 通用快递格式 / Generic tracking format
        "运单[号码]*[：:]*%s*([A-Z0-9]{10,20})",
        "快递[号码]*[：:]*%s*([A-Z0-9]{10,20})",
        "tracking[%s:#]*([A-Z0-9]{10,20})"
    },
    carriers = {
        "顺丰速运", "圆通速递", "中通快递", "申通快递", "韵达快递",
        "EMS", "中国邮政", "UPS", "DHL", "FedEx", "TNT"
    }
}

-- 订单相关模式 / Order-related patterns
local order_patterns = {
    keywords = {
        "订单", "订单号", "商品", "已下单", "已购买",
        "order", "order number", "purchased", "confirmation"
    },
    patterns = {
        "订单号[：:]%s*([A-Z0-9]{8,32})",
        "订单[：:]%s*([%d]{10,20})",
        "order[%s:#]*([A-Z0-9]{6,32})",
        "confirmation[%s:#]*([A-Z0-9]{6,32})"
    }
}

-- 航班相关模式 / Flight-related patterns
local flight_patterns = {
    keywords = {
        "航班", "机票", "登机", "起飞", "到达",
        "flight", "boarding", "departure", "arrival", "airline"
    },
    patterns = {
        "航班号[：:]%s*([A-Z]{2}%d{3,4})",
        "出发[时间]*[：:]%s*(%d%d%d%d-%d%d-%d%d%s+%d%d:%d%d)",
        "到达[时间]*[：:]%s*(%d%d%d%d-%d%d-%d%d%s+%d%d:%d%d)",
        "flight[%s:]*([A-Z]{2}%d{3,4})"
    }
}

-- 酒店相关模式 / Hotel-related patterns
local hotel_patterns = {
    keywords = {
        "酒店", "入住", "退房", "房型", "预订",
        "hotel", "check-in", "check-out", "reservation", "room"
    },
    patterns = {
        "入住[日期]*[：:]%s*(%d+月%d+日)",
        "退房[日期]*[：:]%s*(%d+月%d+日)",
        "酒店[名称]*[：:]%s*(.+)\n",
        "房型[：:]%s*(.+)"
    }
}

-- 账号相关模式 / Account-related patterns
local account_patterns = {
    keywords = {
        "账号", "会员", "积分", "到期", "续费",
        "account", "membership", "points", "expiry", "renewal"
    },
    patterns = {
        "账号[：:]%s*([A-Za-z0-9_%-@%.]+)",
        "会员[到期]*[：:]%s*(%d+月%d+日)",
        "积分[：:]%s*(%d+)",
        "expires?[%s:]*(%d+/%d+/%d+)"
    }
}

--------------------------------------------------------------------------------
-- 解析结果缓存 / Parse Result Cache
--------------------------------------------------------------------------------

-- 解析历史 / Parse history
local parse_history = {}

-- 快递公司映射 / Carrier mapping
local carrier_map = {
    ["SF"] = "顺丰速运",
    ["YT"] = "圆通速递",
    ["YT"] = "中通快递",
    ["ST"] = "申通快递",
    ["YD"] = "韵达快递",
    ["EMS"] = "中国邮政EMS",
    ["JD"] = "京东物流",
    ["EMS"] = "EMS",
    ["UPS"] = "UPS",
    ["DHL"] = "DHL",
    ["FDX"] = "FedEx"
}

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    深度拷贝 / Deep copy
    @param obj object 源对象 / Source object
    @return object 拷贝对象 / Copied object
]]
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

--[[
    提取匹配内容 / Extract matched content
    @param text string 文本 / Text
    @param pattern string 模式 / Pattern
    @return string, table 匹配结果, 捕获组 / Match result, Capture groups
]]
local function extract_match(text, pattern)
    if not text or not pattern then
        return nil, {}
    end

    local matches = {}
    for capture in string.gmatch(text, pattern) do
        table.insert(matches, capture)
    end

    if #matches > 0 then
        return matches[1], matches
    end

    return nil, {}
end

--[[
    检查是否包含关键词 / Check if contains keywords
    @param text string 文本 / Text
    @param keywords table 关键词列表 / Keyword list
    @return boolean, string 是否包含, 匹配的关键词 / Contains, Matched keyword
]]
local function contains_keywords(text, keywords)
    if not text or not keywords then
        return false
    end

    local text_lower = string.lower(text)
    for _, keyword in ipairs(keywords) do
        if string.find(text_lower, string.lower(keyword), 1, true) then
            return true, keyword
        end
    end

    return false
end

--[[
    解析日期 / Parse date
    @param date_str string 日期字符串 / Date string
    @return number 时间戳或 nil / Timestamp or nil
]]
local function parse_date(date_str)
    if not date_str then
        return nil
    end

    -- 格式: X月Y日 / Format: MonthX DayY
    local month, day = string.match(date_str, "(%d+)月(%d+)日")
    if month and day then
        local year = tonumber(os.date("%Y"))
        return os.time({year = year, month = tonumber(month), day = tonumber(day)})
    end

    -- 格式: YYYY-MM-DD
    local year, month, day = string.match(date_str, "(%d+)-(%d+)-(%d+)")
    if year and month and day then
        return os.time({year = tonumber(year), month = tonumber(month), day = tonumber(day)})
    end

    return nil
end

--[[
    生成唯一 ID / Generate unique ID
    @return string 唯一标识 / Unique identifier
]]
local function generate_id()
    return string.format("sp_%s_%d", math.random(1000000, 9999999), os.time())
end

--------------------------------------------------------------------------------
-- 检测类型 / Type Detection
--------------------------------------------------------------------------------

--[[
    检测内容类型 / Detect content type
    @param text string 文本内容 / Text content
    @return string 检测到的类型 / Detected type
]]
function _M.detect_type(text)
    if not text then
        return _M.TYPE.OTHER
    end

    -- 检查各类型关键词 / Check each type's keywords
    if contains_keywords(text, express_patterns.keywords) then
        return _M.TYPE.EXPRESS
    end

    if contains_keywords(text, bill_patterns.keywords) then
        return _M.TYPE.BILL
    end

    if contains_keywords(text, flight_patterns.keywords) then
        return _M.TYPE.FLIGHT
    end

    if contains_keywords(text, hotel_patterns.keywords) then
        return _M.TYPE.HOTEL
    end

    if contains_keywords(text, order_patterns.keywords) then
        return _M.TYPE.ORDER
    end

    if contains_keywords(text, account_patterns.keywords) then
        return _M.TYPE.ACCOUNT
    end

    return _M.TYPE.OTHER
end

--------------------------------------------------------------------------------
-- 账单解析 / Bill Parsing
--------------------------------------------------------------------------------

--[[
    解析账单信息 / Parse bill information
    @param text string 邮件正文 / Email body
    @return table, nil 账单信息或 nil / Bill info or nil
]]
function _M.parse_bill(text)
    if not text then
        return nil
    end

    local _, has_bill = contains_keywords(text, bill_patterns.keywords)
    if not has_bill then
        return nil
    end

    local bill = {
        type = _M.TYPE.BILL,
        id = generate_id(),
        bill_date = nil,
        due_date = nil,
        amount = nil,
        currency = "CNY",
        details = {}
    }

    -- 提取日期 / Extract dates
    for _, pattern in ipairs(bill_patterns.patterns) do
        local match = string.match(text, pattern)
        if match then
            if string.find(pattern, "账单日") then
                bill.bill_date = parse_date(match)
            elseif string.find(pattern, "还款日") or string.find(pattern, "到期") then
                bill.due_date = parse_date(match)
            elseif string.find(pattern, "金额") then
                bill.amount = tonumber(match)
            end
        end
    end

    -- 检查是否有有效信息 / Check if has valid info
    if bill.bill_date or bill.due_date or bill.amount then
        return bill
    end

    return nil
end

--------------------------------------------------------------------------------
-- 快递解析 / Express Parsing
--------------------------------------------------------------------------------

--[[
    解析快递信息 / Parse express information
    @param text string 邮件正文 / Email body
    @return table, nil 快递信息列表或 nil / Express info list or nil
]]
function _M.parse_express(text)
    if not text then
        return nil
    end

    local _, has_express = contains_keywords(text, express_patterns.keywords)
    if not has_express then
        return nil
    end

    local express_list = {}

    -- 按模式匹配 / Match by patterns
    for _, pattern in ipairs(express_patterns.patterns) do
        local full_text = text
        while true do
            local match = string.match(full_text, pattern)
            if not match then
                break
            end

            local tracking_number = match

            -- 检测快递公司 / Detect carrier
            local carrier = "未知"
            for code, name in pairs(carrier_map) do
                if string.find(tracking_number, code) then
                    carrier = name
                    break
                end
            end

            -- 检测国内主要快递 / Detect domestic express
            if string.match(tracking_number, "^%d%d%d%d%d%d%d%d%d%d$") and #tracking_number >= 10 then
                carrier = "国内快递"
            end

            local express = {
                type = _M.TYPE.EXPRESS,
                id = generate_id(),
                tracking_number = tracking_number,
                carrier = carrier,
                status = "待查询",
                details = {}
            }

            table.insert(express_list, express)

            -- 移动到下一个匹配位置 / Move to next match position
            full_text = string.sub(full_text, string.find(full_text, tracking_number) + #tracking_number)
        end
    end

    -- 手动指定快递公司 / Manually specified carrier
    for _, carrier in ipairs(express_patterns.carriers) do
        if string.find(text, carrier) then
            -- 如果还没检测到快递单号，可能需要用户手动输入 / If no tracking number found, user may need to input manually
            if #express_list == 0 then
                local express = {
                    type = _M.TYPE.EXPRESS,
                    id = generate_id(),
                    carrier = carrier,
                    tracking_number = nil,
                    status = "待补充单号",
                    details = {}
                }
                table.insert(express_list, express)
            end
            break
        end
    end

    if #express_list > 0 then
        return express_list
    end

    return nil
end

--------------------------------------------------------------------------------
-- 订单解析 / Order Parsing
--------------------------------------------------------------------------------

--[[
    解析订单信息 / Parse order information
    @param text string 邮件正文 / Email body
    @return table, nil 订单信息或 nil / Order info or nil
]]
function _M.parse_order(text)
    if not text then
        return nil
    end

    local _, has_order = contains_keywords(text, order_patterns.keywords)
    if not has_order then
        return nil
    end

    local order = {
        type = _M.TYPE.ORDER,
        id = generate_id(),
        order_number = nil,
        amount = nil,
        currency = "CNY",
        status = "已下单",
        details = {}
    }

    -- 提取订单号 / Extract order number
    for _, pattern in ipairs(order_patterns.patterns) do
        local match = string.match(text, pattern)
        if match then
            order.order_number = match
            break
        end
    end

    -- 提取金额 / Extract amount
    local amount = string.match(text, "[¥$]?([%d%.]+)")
    if amount then
        order.amount = tonumber(amount)
    end

    if order.order_number then
        return order
    end

    return nil
end

--------------------------------------------------------------------------------
-- 航班解析 / Flight Parsing
--------------------------------------------------------------------------------

--[[
    解析航班信息 / Parse flight information
    @param text string 邮件正文 / Email body
    @return table, nil 航班信息或 nil / Flight info or nil
]]
function _M.parse_flight(text)
    if not text then
        return nil
    end

    local _, has_flight = contains_keywords(text, flight_patterns.keywords)
    if not has_flight then
        return nil
    end

    local flight = {
        type = _M.TYPE.FLIGHT,
        id = generate_id(),
        flight_number = nil,
        departure = {},
        arrival = {},
        details = {}
    }

    -- 提取航班号 / Extract flight number
    for _, pattern in ipairs(flight_patterns.patterns) do
        local match = string.match(text, pattern)
        if match then
            if string.find(pattern, "航班号") then
                flight.flight_number = match
            elseif string.find(pattern, "出发") then
                flight.departure.time = parse_date(match)
            elseif string.find(pattern, "到达") then
                flight.arrival.time = parse_date(match)
            end
        end
    end

    if flight.flight_number or flight.departure.time then
        return flight
    end

    return nil
end

--------------------------------------------------------------------------------
-- 酒店解析 / Hotel Parsing
--------------------------------------------------------------------------------

--[[
    解析酒店信息 / Parse hotel information
    @param text string 邮件正文 / Email body
    @return table, nil 酒店信息或 nil / Hotel info or nil
]]
function _M.parse_hotel(text)
    if not text then
        return nil
    end

    local _, has_hotel = contains_keywords(text, hotel_patterns.keywords)
    if not has_hotel then
        return nil
    end

    local hotel = {
        type = _M.TYPE.HOTEL,
        id = generate_id(),
        name = nil,
        check_in = nil,
        check_out = nil,
        room_type = nil,
        details = {}
    }

    -- 提取信息 / Extract info
    for _, pattern in ipairs(hotel_patterns.patterns) do
        local match = string.match(text, pattern)
        if match then
            if string.find(pattern, "酒店") then
                hotel.name = match
            elseif string.find(pattern, "入住") then
                hotel.check_in = parse_date(match)
            elseif string.find(pattern, "退房") then
                hotel.check_out = parse_date(match)
            elseif string.find(pattern, "房型") then
                hotel.room_type = match
            end
        end
    end

    if hotel.name or hotel.check_in then
        return hotel
    end

    return nil
end

--------------------------------------------------------------------------------
-- 账号解析 / Account Parsing
--------------------------------------------------------------------------------

--[[
    解析账号信息 / Parse account information
    @param text string 邮件正文 / Email body
    @return table, nil 账号信息或 nil / Account info or nil
]]
function _M.parse_account(text)
    if not text then
        return nil
    end

    local _, has_account = contains_keywords(text, account_patterns.keywords)
    if not has_account then
        return nil
    end

    local account = {
        type = _M.TYPE.ACCOUNT,
        id = generate_id(),
        username = nil,
        expiry_date = nil,
        points = nil,
        details = {}
    }

    -- 提取信息 / Extract info
    for _, pattern in ipairs(account_patterns.patterns) do
        local match = string.match(text, pattern)
        if match then
            if string.find(pattern, "账号") then
                account.username = match
            elseif string.find(pattern, "到期") then
                account.expiry_date = parse_date(match)
            elseif string.find(pattern, "积分") then
                account.points = tonumber(match)
            end
        end
    end

    if account.username or account.expiry_date then
        return account
    end

    return nil
end

--------------------------------------------------------------------------------
-- 统一解析接口 / Unified Parse Interface
--------------------------------------------------------------------------------

--[[
    解析邮件内容 / Parse email content
    @param email table 邮件信息 / Email info
        - subject: string 主题 / Subject
        - body: string 正文 / Body
        - from: string 发件人 / Sender
    @return table 解析结果列表 / Parse result list
        - {type, data, confidence}
]]
function _M.parse(email)
    if not email then
        return {}
    end

    local text = (email.subject or "") .. " " .. (email.body or "")
    local results = {}

    -- 检测类型 / Detect type
    local detected_type = _M.detect_type(text)

    -- 根据类型解析 / Parse based on type
    if detected_type == _M.TYPE.BILL then
        local bill = _M.parse_bill(text)
        if bill then
            table.insert(results, {
                type = _M.TYPE.BILL,
                data = bill,
                confidence = 90
            })
        end
    end

    if detected_type == _M.TYPE.EXPRESS then
        local express_list = _M.parse_express(text)
        if express_list then
            for _, express in ipairs(express_list) do
                table.insert(results, {
                    type = _M.TYPE.EXPRESS,
                    data = express,
                    confidence = 85
                })
            end
        end
    end

    if detected_type == _M.TYPE.ORDER then
        local order = _M.parse_order(text)
        if order then
            table.insert(results, {
                type = _M.TYPE.ORDER,
                data = order,
                confidence = 80
            })
        end
    end

    if detected_type == _M.TYPE.FLIGHT then
        local flight = _M.parse_flight(text)
        if flight then
            table.insert(results, {
                type = _M.TYPE.FLIGHT,
                data = flight,
                confidence = 85
            })
        end
    end

    if detected_type == _M.TYPE.HOTEL then
        local hotel = _M.parse_hotel(text)
        if hotel then
            table.insert(results, {
                type = _M.TYPE.HOTEL,
                data = hotel,
                confidence = 80
            })
        end
    end

    if detected_type == _M.TYPE.ACCOUNT then
        local account = _M.parse_account(text)
        if account then
            table.insert(results, {
                type = _M.TYPE.ACCOUNT,
                data = account,
                confidence = 75
            })
        end
    end

    -- 记录解析历史 / Record parse history
    if email.subject then
        parse_history[email.subject] = {
            timestamp = os.time(),
            results = results
        }
    end

    return results
end

--------------------------------------------------------------------------------
-- 历史记录 / History
--------------------------------------------------------------------------------

--[[
    获取解析历史 / Get parse history
    @param options table 查询选项 / Query options
        - type: string 按类型筛选 / Filter by type
        - limit: number 返回数量 / Return limit
    @return table 历史记录 / History
]]
function _M.get_history(options)
    options = options or {}
    local result = {}

    for subject, record in pairs(parse_history) do
        local include = true

        if options.type then
            include = false
            for _, r in ipairs(record.results) do
                if r.type == options.type then
                    include = true
                    break
                end
            end
        end

        if include then
            table.insert(result, {
                subject = subject,
                timestamp = record.timestamp,
                results = record.results
            })
        end
    end

    -- 排序 / Sort
    table.sort(result, function(a, b)
        return a.timestamp > b.timestamp
    end)

    -- 限制 / Limit
    if options.limit then
        local limited = {}
        for i = 1, math.min(options.limit, #result) do
            limited[i] = result[i]
        end
        result = limited
    end

    return result
end

--------------------------------------------------------------------------------
-- 创建日历事件 / Create Calendar Event
--------------------------------------------------------------------------------

--[[
    从解析结果创建日历事件 / Create calendar event from parse result
    @param parse_result table 解析结果 / Parse result
    @return table 日历事件数据 / Calendar event data
]]
function _M.to_calendar_event(parse_result)
    local data = parse_result.data
    local event = {
        title = "",
        type = "reminder",
        source = "smart_parse"
    }

    if data.type == _M.TYPE.BILL then
        event.title = "账单到期"
        if data.due_date then
            event.start_time = data.due_date
            event.end_time = data.due_date + 86400
        end
        if data.amount then
            event.description = string.format("应还金额: ¥%.2f", data.amount)
        end
    elseif data.type == _M.TYPE.EXPRESS then
        event.title = "快递待取"
        event.description = string.format("快递单号: %s\n快递公司: %s",
            data.tracking_number or "待补充", data.carrier)
    elseif data.type == _M.TYPE.FLIGHT then
        event.title = "航班: " .. (data.flight_number or "")
        if data.departure and data.departure.time then
            event.start_time = data.departure.time
        end
    elseif data.type == _M.TYPE.HOTEL then
        event.title = "酒店入住: " .. (data.name or "")
        if data.check_in then
            event.start_time = data.check_in
        end
        if data.check_out then
            event.end_time = data.check_out
        end
    elseif data.type == _M.TYPE.ACCOUNT then
        event.title = "账号到期"
        if data.expiry_date then
            event.start_time = data.expiry_date
            event.end_time = data.expiry_date + 86400
        end
    end

    return event
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M

--[[
    Security Utilities Module
    安全工具模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流
    Provides secure utilities for JSON parsing, command execution,
    and input validation to replace unsafe loadstring and io.popen.
    提供安全的 JSON 解析、命令执行和输入验证工具，
    用于替代不安全的 loadstring 和 io.popen。

    Author: Microbiosis (明微)
]]
local _M = {}
-- ============================================================================
-- Load Submodules / 加载子模块
-- ============================================================================
local json_parser = require("xiyuan.lib.utils.json_parser")
local validation = require("xiyuan.lib.utils.validation")
-- ============================================================================
-- Merge JSON Functions / 合并 JSON 函数
-- ============================================================================
-- 安全 JSON 解析
_M.safe_json_decode = json_parser.safe_json_decode
-- 简单 JSON 解析器
_M.manual_json_parse = json_parser.manual_json_parse
-- JSON 对象解析
_M.parse_json_object = json_parser.parse_object
-- JSON 数组解析
_M.parse_json_array = json_parser.parse_array
-- ============================================================================
-- Merge Validation Functions / 合并验证函数
-- ============================================================================
-- 路径验证
_M.validate_path = validation.validate_path
-- 路径清理
_M.sanitize_path = validation.sanitize_path
-- 带基础目录的路径清理
_M.sanitize_path_with_base = validation.sanitize_path_with_base
-- 参数清理
_M.sanitize_arg = validation.sanitize_arg
-- 标识符验证
_M.validate_identifier = validation.validate_identifier
-- 安全代码加载
_M.safe_load = validation.safe_load
-- 安全代码执行
_M.safe_execute = validation.safe_execute
-- 安全文件读取
_M.read_file = validation.read_file
-- 安全文件写入
_M.write_file = validation.write_file
-- UTF-8 验证
_M.is_valid_utf8 = validation.is_valid_utf8
-- UTF-8 字符长度
_M.utf8_char_len = validation.utf8_char_len
-- UTF-8 子串
_M.utf8_sub = validation.utf8_sub
-- UTF-8 字符串长度
_M.utf8_len = validation.utf8_len
-- 安全文件加载
_M.safe_loadfile = validation.safe_loadfile
-- ============================================================================
-- Module Information / 模块信息
-- ============================================================================
_M._VERSION = "v1.0.0"
return _M

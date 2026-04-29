--[[
    GUI 启动命令
    GUI Launch Command
]]

local _M = {}

--[[
    运行 GUI
    @param project_root string 项目根目录
    @param args table 命令参数
]]
function _M.run(project_root, args)
    print("[*] 启动 GUI 界面...")
    print("")

    -- 加载 GUI 模块
    local ok, gui = pcall(require, "xiyuan.gui")
    if not ok then
        print("[!] GUI 模块加载失败: " .. tostring(gui))
        return
    end

    -- 加载演示数据
    gui.load_demo_data()

    -- 渲染 HTML
    local html = gui.render()

    if html and #html > 0 then
        -- 输出 HTML 长度
        print("[+] GUI HTML 已生成 (" .. #html .. " bytes)")

        -- 如果有输出文件，写入文件
        local output_file = args and args[1]
        if output_file then
            local f = io.open(output_file, "w")
            if f then
                f:write(html)
                f:close()
                print("[+] 已保存到: " .. output_file)
            else
                print("[!] 无法写入文件: " .. output_file)
            end
        else
            -- 输出到标准输出（用于重定向）
            print("")
            print(html)
        end
    else
        print("[!] GUI 渲染失败")
    end
end

return _M

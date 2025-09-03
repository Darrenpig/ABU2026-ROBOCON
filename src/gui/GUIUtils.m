classdef GUIUtils < handle
    % GUIUtils - GUI工具类
    % 提供ABU2026机器人路径规划系统GUI的通用工具和辅助功能
    % 包括颜色管理、图标处理、布局辅助、数据格式化等功能
    
    properties (Constant)
        % 颜色定义
        COLORS = struct(...
            'primary', [0.2, 0.6, 1.0], ...          % 主色调
            'secondary', [0.5, 0.5, 0.5], ...        % 次要色
            'success', [0.2, 0.8, 0.2], ...          % 成功色
            'warning', [1.0, 0.6, 0.0], ...          % 警告色
            'error', [1.0, 0.2, 0.2], ...            % 错误色
            'info', [0.0, 0.7, 1.0], ...             % 信息色
            'background', [0.95, 0.95, 0.95], ...    % 背景色
            'panel', [1.0, 1.0, 1.0], ...            % 面板色
            'border', [0.8, 0.8, 0.8], ...           % 边框色
            'text', [0.2, 0.2, 0.2], ...             % 文本色
            'disabled', [0.7, 0.7, 0.7] ...          % 禁用色
        );
        
        % 字体定义
        FONTS = struct(...
            'default', 'Arial', ...
            'title', 'Arial', ...
            'mono', 'Courier New' ...
        );
        
        % 字体大小
        FONT_SIZES = struct(...
            'small', 8, ...
            'normal', 10, ...
            'large', 12, ...
            'title', 14, ...
            'header', 16 ...
        );
        
        % 间距定义
        SPACING = struct(...
            'tiny', 2, ...
            'small', 5, ...
            'normal', 10, ...
            'large', 15, ...
            'xlarge', 20 ...
        );
        
        % 图标定义（使用Unicode字符）
        ICONS = struct(...
            'play', '▶', ...
            'pause', '⏸', ...
            'stop', '⏹', ...
            'refresh', '🔄', ...
            'settings', '⚙', ...
            'info', 'ℹ', ...
            'warning', '⚠', ...
            'error', '❌', ...
            'success', '✅', ...
            'robot', '🤖', ...
            'map', '🗺', ...
            'target', '🎯', ...
            'path', '📍', ...
            'save', '💾', ...
            'load', '📁', ...
            'export', '📤', ...
            'import', '📥', ...
            'close', '✖', ...
            'minimize', '➖', ...
            'maximize', '⬜', ...
            'help', '❓' ...
        );
    end
    
    methods (Static)
        %% 颜色相关方法
        function color = getColor(colorName)
            % 获取预定义颜色
            % 输入: colorName - 颜色名称
            % 输出: color - RGB颜色值
            
            if isfield(GUIUtils.COLORS, colorName)
                color = GUIUtils.COLORS.(colorName);
            else
                color = [0, 0, 0]; % 默认黑色
                warning('Unknown color name: %s', colorName);
            end
        end
        
        function color = lightenColor(baseColor, factor)
            % 使颜色变亮
            % 输入: baseColor - 基础颜色
            %       factor - 变亮因子 (0-1)
            % 输出: color - 变亮后的颜色
            
            if nargin < 2
                factor = 0.3;
            end
            
            color = baseColor + (1 - baseColor) * factor;
            color = min(color, 1);
        end
        
        function color = darkenColor(baseColor, factor)
            % 使颜色变暗
            % 输入: baseColor - 基础颜色
            %       factor - 变暗因子 (0-1)
            % 输出: color - 变暗后的颜色
            
            if nargin < 2
                factor = 0.3;
            end
            
            color = baseColor * (1 - factor);
            color = max(color, 0);
        end
        
        function color = blendColors(color1, color2, ratio)
            % 混合两种颜色
            % 输入: color1 - 第一种颜色
            %       color2 - 第二种颜色
            %       ratio - 混合比例 (0-1)
            % 输出: color - 混合后的颜色
            
            if nargin < 3
                ratio = 0.5;
            end
            
            color = color1 * (1 - ratio) + color2 * ratio;
        end
        
        function colormap = generateColormap(baseColor, steps)
            % 生成颜色映射
            % 输入: baseColor - 基础颜色
            %       steps - 步数
            % 输出: colormap - 颜色映射矩阵
            
            if nargin < 2
                steps = 64;
            end
            
            colormap = zeros(steps, 3);
            for i = 1:steps
                factor = (i - 1) / (steps - 1);
                colormap(i, :) = GUIUtils.blendColors([1, 1, 1], baseColor, factor);
            end
        end
        
        %% 字体相关方法
        function font = getFont(fontType)
            % 获取预定义字体
            % 输入: fontType - 字体类型
            % 输出: font - 字体名称
            
            if isfield(GUIUtils.FONTS, fontType)
                font = GUIUtils.FONTS.(fontType);
            else
                font = GUIUtils.FONTS.default;
                warning('Unknown font type: %s', fontType);
            end
        end
        
        function size = getFontSize(sizeType)
            % 获取预定义字体大小
            % 输入: sizeType - 大小类型
            % 输出: size - 字体大小
            
            if isfield(GUIUtils.FONT_SIZES, sizeType)
                size = GUIUtils.FONT_SIZES.(sizeType);
            else
                size = GUIUtils.FONT_SIZES.normal;
                warning('Unknown font size type: %s', sizeType);
            end
        end
        
        %% 布局相关方法
        function spacing = getSpacing(spacingType)
            % 获取预定义间距
            % 输入: spacingType - 间距类型
            % 输出: spacing - 间距值
            
            if isfield(GUIUtils.SPACING, spacingType)
                spacing = GUIUtils.SPACING.(spacingType);
            else
                spacing = GUIUtils.SPACING.normal;
                warning('Unknown spacing type: %s', spacingType);
            end
        end
        
        function position = centerComponent(parentSize, componentSize)
            % 居中组件
            % 输入: parentSize - 父容器大小 [width, height]
            %       componentSize - 组件大小 [width, height]
            % 输出: position - 居中位置 [x, y]
            
            x = (parentSize(1) - componentSize(1)) / 2;
            y = (parentSize(2) - componentSize(2)) / 2;
            position = [x, y];
        end
        
        function positions = arrangeGrid(containerSize, itemSize, rows, cols, spacing)
            % 网格布局
            % 输入: containerSize - 容器大小 [width, height]
            %       itemSize - 项目大小 [width, height]
            %       rows - 行数
            %       cols - 列数
            %       spacing - 间距
            % 输出: positions - 位置数组
            
            if nargin < 5
                spacing = GUIUtils.SPACING.normal;
            end
            
            positions = zeros(rows * cols, 4);
            
            totalWidth = cols * itemSize(1) + (cols - 1) * spacing;
            totalHeight = rows * itemSize(2) + (rows - 1) * spacing;
            
            startX = (containerSize(1) - totalWidth) / 2;
            startY = (containerSize(2) - totalHeight) / 2;
            
            idx = 1;
            for r = 1:rows
                for c = 1:cols
                    x = startX + (c - 1) * (itemSize(1) + spacing);
                    y = startY + (r - 1) * (itemSize(2) + spacing);
                    positions(idx, :) = [x, y, itemSize(1), itemSize(2)];
                    idx = idx + 1;
                end
            end
        end
        
        function positions = arrangeVertical(containerSize, itemSizes, spacing)
            % 垂直布局
            % 输入: containerSize - 容器大小 [width, height]
            %       itemSizes - 项目大小数组 [n x 2]
            %       spacing - 间距
            % 输出: positions - 位置数组
            
            if nargin < 3
                spacing = GUIUtils.SPACING.normal;
            end
            
            numItems = size(itemSizes, 1);
            positions = zeros(numItems, 4);
            
            totalHeight = sum(itemSizes(:, 2)) + (numItems - 1) * spacing;
            startY = (containerSize(2) - totalHeight) / 2;
            
            currentY = startY;
            for i = 1:numItems
                x = (containerSize(1) - itemSizes(i, 1)) / 2;
                positions(i, :) = [x, currentY, itemSizes(i, 1), itemSizes(i, 2)];
                currentY = currentY + itemSizes(i, 2) + spacing;
            end
        end
        
        function positions = arrangeHorizontal(containerSize, itemSizes, spacing)
            % 水平布局
            % 输入: containerSize - 容器大小 [width, height]
            %       itemSizes - 项目大小数组 [n x 2]
            %       spacing - 间距
            % 输出: positions - 位置数组
            
            if nargin < 3
                spacing = GUIUtils.SPACING.normal;
            end
            
            numItems = size(itemSizes, 1);
            positions = zeros(numItems, 4);
            
            totalWidth = sum(itemSizes(:, 1)) + (numItems - 1) * spacing;
            startX = (containerSize(1) - totalWidth) / 2;
            
            currentX = startX;
            for i = 1:numItems
                y = (containerSize(2) - itemSizes(i, 2)) / 2;
                positions(i, :) = [currentX, y, itemSizes(i, 1), itemSizes(i, 2)];
                currentX = currentX + itemSizes(i, 1) + spacing;
            end
        end
        
        %% 图标相关方法
        function icon = getIcon(iconName)
            % 获取预定义图标
            % 输入: iconName - 图标名称
            % 输出: icon - 图标字符
            
            if isfield(GUIUtils.ICONS, iconName)
                icon = GUIUtils.ICONS.(iconName);
            else
                icon = '?';
                warning('Unknown icon name: %s', iconName);
            end
        end
        
        function button = createIconButton(parent, iconName, callback, tooltip)
            % 创建图标按钮
            % 输入: parent - 父容器
            %       iconName - 图标名称
            %       callback - 回调函数
            %       tooltip - 工具提示
            % 输出: button - 按钮句柄
            
            icon = GUIUtils.getIcon(iconName);
            
            button = uicontrol('Parent', parent, ...
                'Style', 'pushbutton', ...
                'String', icon, ...
                'FontName', GUIUtils.getFont('default'), ...
                'FontSize', GUIUtils.getFontSize('normal'), ...
                'BackgroundColor', GUIUtils.getColor('panel'), ...
                'ForegroundColor', GUIUtils.getColor('text'));
            
            if nargin >= 3 && ~isempty(callback)
                set(button, 'Callback', callback);
            end
            
            if nargin >= 4 && ~isempty(tooltip)
                set(button, 'TooltipString', tooltip);
            end
        end
        
        %% 数据格式化方法
        function str = formatNumber(value, precision)
            % 格式化数字
            % 输入: value - 数值
            %       precision - 精度
            % 输出: str - 格式化字符串
            
            if nargin < 2
                precision = 2;
            end
            
            if abs(value) >= 1e6
                str = sprintf('%.1fM', value / 1e6);
            elseif abs(value) >= 1e3
                str = sprintf('%.1fK', value / 1e3);
            else
                formatStr = sprintf('%%.%df', precision);
                str = sprintf(formatStr, value);
            end
        end
        
        function str = formatTime(seconds)
            % 格式化时间
            % 输入: seconds - 秒数
            % 输出: str - 格式化时间字符串
            
            if seconds < 60
                str = sprintf('%.1fs', seconds);
            elseif seconds < 3600
                minutes = floor(seconds / 60);
                secs = mod(seconds, 60);
                str = sprintf('%dm %.1fs', minutes, secs);
            else
                hours = floor(seconds / 3600);
                minutes = floor(mod(seconds, 3600) / 60);
                secs = mod(seconds, 60);
                str = sprintf('%dh %dm %.1fs', hours, minutes, secs);
            end
        end
        
        function str = formatBytes(bytes)
            % 格式化字节数
            % 输入: bytes - 字节数
            % 输出: str - 格式化字符串
            
            units = {'B', 'KB', 'MB', 'GB', 'TB'};
            unitIndex = 1;
            value = bytes;
            
            while value >= 1024 && unitIndex < length(units)
                value = value / 1024;
                unitIndex = unitIndex + 1;
            end
            
            if unitIndex == 1
                str = sprintf('%.0f %s', value, units{unitIndex});
            else
                str = sprintf('%.1f %s', value, units{unitIndex});
            end
        end
        
        function str = formatPercentage(value)
            % 格式化百分比
            % 输入: value - 数值 (0-1)
            % 输出: str - 百分比字符串
            
            str = sprintf('%.1f%%', value * 100);
        end
        
        %% 对话框方法
        function result = showConfirmDialog(message, title)
            % 显示确认对话框
            % 输入: message - 消息内容
            %       title - 对话框标题
            % 输出: result - 用户选择 (true/false)
            
            if nargin < 2
                title = 'Confirm';
            end
            
            answer = questdlg(message, title, 'Yes', 'No', 'Yes');
            result = strcmp(answer, 'Yes');
        end
        
        function showInfoDialog(message, title)
            % 显示信息对话框
            % 输入: message - 消息内容
            %       title - 对话框标题
            
            if nargin < 2
                title = 'Information';
            end
            
            msgbox(message, title, 'help');
        end
        
        function showWarningDialog(message, title)
            % 显示警告对话框
            % 输入: message - 消息内容
            %       title - 对话框标题
            
            if nargin < 2
                title = 'Warning';
            end
            
            msgbox(message, title, 'warn');
        end
        
        function showErrorDialog(message, title)
            % 显示错误对话框
            % 输入: message - 消息内容
            %       title - 对话框标题
            
            if nargin < 2
                title = 'Error';
            end
            
            msgbox(message, title, 'error');
        end
        
        function result = showInputDialog(prompt, title, defaultValue)
            % 显示输入对话框
            % 输入: prompt - 提示信息
            %       title - 对话框标题
            %       defaultValue - 默认值
            % 输出: result - 用户输入
            
            if nargin < 2
                title = 'Input';
            end
            
            if nargin < 3
                defaultValue = '';
            end
            
            answer = inputdlg(prompt, title, 1, {defaultValue});
            
            if ~isempty(answer)
                result = answer{1};
            else
                result = '';
            end
        end
        
        %% 文件操作方法
        function [filename, pathname] = selectFile(filterSpec, title)
            % 选择文件
            % 输入: filterSpec - 文件过滤器
            %       title - 对话框标题
            % 输出: filename - 文件名
            %       pathname - 路径名
            
            if nargin < 1
                filterSpec = '*.*';
            end
            
            if nargin < 2
                title = 'Select File';
            end
            
            [filename, pathname] = uigetfile(filterSpec, title);
        end
        
        function [filename, pathname] = saveFile(filterSpec, title, defaultName)
            % 保存文件
            % 输入: filterSpec - 文件过滤器
            %       title - 对话框标题
            %       defaultName - 默认文件名
            % 输出: filename - 文件名
            %       pathname - 路径名
            
            if nargin < 1
                filterSpec = '*.*';
            end
            
            if nargin < 2
                title = 'Save File';
            end
            
            if nargin < 3
                defaultName = 'untitled';
            end
            
            [filename, pathname] = uiputfile(filterSpec, title, defaultName);
        end
        
        function pathname = selectFolder(title)
            % 选择文件夹
            % 输入: title - 对话框标题
            % 输出: pathname - 路径名
            
            if nargin < 1
                title = 'Select Folder';
            end
            
            pathname = uigetdir('', title);
        end
        
        %% 组件样式方法
        function applyButtonStyle(button, styleType)
            % 应用按钮样式
            % 输入: button - 按钮句柄
            %       styleType - 样式类型
            
            if nargin < 2
                styleType = 'default';
            end
            
            switch lower(styleType)
                case 'primary'
                    set(button, 'BackgroundColor', GUIUtils.getColor('primary'), ...
                        'ForegroundColor', [1, 1, 1]);
                    
                case 'success'
                    set(button, 'BackgroundColor', GUIUtils.getColor('success'), ...
                        'ForegroundColor', [1, 1, 1]);
                    
                case 'warning'
                    set(button, 'BackgroundColor', GUIUtils.getColor('warning'), ...
                        'ForegroundColor', [1, 1, 1]);
                    
                case 'error'
                    set(button, 'BackgroundColor', GUIUtils.getColor('error'), ...
                        'ForegroundColor', [1, 1, 1]);
                    
                otherwise
                    set(button, 'BackgroundColor', GUIUtils.getColor('panel'), ...
                        'ForegroundColor', GUIUtils.getColor('text'));
            end
            
            set(button, 'FontName', GUIUtils.getFont('default'), ...
                'FontSize', GUIUtils.getFontSize('normal'));
        end
        
        function applyPanelStyle(panel)
            % 应用面板样式
            % 输入: panel - 面板句柄
            
            set(panel, 'BackgroundColor', GUIUtils.getColor('panel'), ...
                'BorderType', 'line', ...
                'BorderWidth', 1, ...
                'HighlightColor', GUIUtils.getColor('border'));
        end
        
        function applyTextStyle(textControl, styleType)
            % 应用文本样式
            % 输入: textControl - 文本控件句柄
            %       styleType - 样式类型
            
            if nargin < 2
                styleType = 'normal';
            end
            
            switch lower(styleType)
                case 'title'
                    set(textControl, 'FontName', GUIUtils.getFont('title'), ...
                        'FontSize', GUIUtils.getFontSize('title'), ...
                        'FontWeight', 'bold');
                    
                case 'header'
                    set(textControl, 'FontName', GUIUtils.getFont('default'), ...
                        'FontSize', GUIUtils.getFontSize('header'), ...
                        'FontWeight', 'bold');
                    
                case 'mono'
                    set(textControl, 'FontName', GUIUtils.getFont('mono'), ...
                        'FontSize', GUIUtils.getFontSize('normal'));
                    
                otherwise
                    set(textControl, 'FontName', GUIUtils.getFont('default'), ...
                        'FontSize', GUIUtils.getFontSize('normal'));
            end
            
            set(textControl, 'ForegroundColor', GUIUtils.getColor('text'));
        end
        
        %% 动画效果方法
        function animateProperty(handle, property, startValue, endValue, duration, easing)
            % 属性动画
            % 输入: handle - 对象句柄
            %       property - 属性名称
            %       startValue - 起始值
            %       endValue - 结束值
            %       duration - 持续时间(秒)
            %       easing - 缓动函数
            
            if nargin < 6
                easing = 'linear';
            end
            
            steps = 30;
            stepDuration = duration / steps;
            
            for i = 1:steps
                t = i / steps;
                
                % 应用缓动函数
                switch lower(easing)
                    case 'easein'
                        t = t^2;
                    case 'easeout'
                        t = 1 - (1-t)^2;
                    case 'easeinout'
                        if t < 0.5
                            t = 2*t^2;
                        else
                            t = 1 - 2*(1-t)^2;
                        end
                end
                
                currentValue = startValue + (endValue - startValue) * t;
                
                try
                    set(handle, property, currentValue);
                    pause(stepDuration);
                catch
                    break;
                end
            end
        end
        
        function fadeIn(handle, duration)
            % 淡入效果
            % 输入: handle - 对象句柄
            %       duration - 持续时间
            
            if nargin < 2
                duration = 0.5;
            end
            
            set(handle, 'Visible', 'on');
            
            if isprop(handle, 'Alpha')
                GUIUtils.animateProperty(handle, 'Alpha', 0, 1, duration, 'easeout');
            end
        end
        
        function fadeOut(handle, duration)
            % 淡出效果
            % 输入: handle - 对象句柄
            %       duration - 持续时间
            
            if nargin < 2
                duration = 0.5;
            end
            
            if isprop(handle, 'Alpha')
                GUIUtils.animateProperty(handle, 'Alpha', 1, 0, duration, 'easein');
            end
            
            set(handle, 'Visible', 'off');
        end
        
        %% 实用工具方法
        function position = getScreenCenter()
            % 获取屏幕中心位置
            % 输出: position - 屏幕中心位置 [x, y]
            
            screenSize = get(0, 'ScreenSize');
            position = [screenSize(3)/2, screenSize(4)/2];
        end
        
        function size = getScreenSize()
            % 获取屏幕大小
            % 输出: size - 屏幕大小 [width, height]
            
            screenSize = get(0, 'ScreenSize');
            size = [screenSize(3), screenSize(4)];
        end
        
        function isValid = isValidHandle(handle)
            % 检查句柄是否有效
            % 输入: handle - 对象句柄
            % 输出: isValid - 是否有效
            
            isValid = ~isempty(handle) && ishandle(handle) && isvalid(handle);
        end
        
        function enableControl(control, enable)
            % 启用/禁用控件
            % 输入: control - 控件句柄
            %       enable - 是否启用
            
            if enable
                set(control, 'Enable', 'on');
            else
                set(control, 'Enable', 'off');
            end
        end
        
        function setControlVisibility(control, visible)
            % 设置控件可见性
            % 输入: control - 控件句柄
            %       visible - 是否可见
            
            if visible
                set(control, 'Visible', 'on');
            else
                set(control, 'Visible', 'off');
            end
        end
        
        function updateProgressBar(progressBar, value, maxValue)
            % 更新进度条
            % 输入: progressBar - 进度条句柄
            %       value - 当前值
            %       maxValue - 最大值
            
            if nargin < 3
                maxValue = 100;
            end
            
            percentage = min(max(value / maxValue, 0), 1);
            
            % 简化的进度条实现
            if isprop(progressBar, 'Value')
                set(progressBar, 'Value', percentage);
            elseif isprop(progressBar, 'String')
                barLength = 20;
                filledLength = round(percentage * barLength);
                bar = [repmat('█', 1, filledLength), repmat('░', 1, barLength - filledLength)];
                set(progressBar, 'String', sprintf('%s %.1f%%', bar, percentage * 100));
            end
        end
    end
end
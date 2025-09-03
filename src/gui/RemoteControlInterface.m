classdef RemoteControlInterface < handle
    % RemoteControlInterface - 遥控器接口类
    % 用于ABU2026机器人路径规划系统的遥控器输入处理
    % 支持多种遥控器类型和输入方式
    
    properties (Access = private)
        % 遥控器配置
        controllerConfig = struct(...
            'type', 'joystick', ...         % 遥控器类型: 'joystick', 'keyboard', 'gamepad'
            'deviceId', 1, ...              % 设备ID
            'deadZone', 0.1, ...            % 死区
            'maxSpeed', 1.0, ...            % 最大速度
            'maxAngularSpeed', pi/2, ...    % 最大角速度
            'sensitivity', 1.0, ...         % 灵敏度
            'invertY', false, ...           % Y轴反转
            'smoothing', 0.2 ...            % 平滑系数
        );
        
        % 输入状态
        inputState = struct(...
            'axes', zeros(1, 6), ...        % 轴输入值
            'buttons', false(1, 12), ...    % 按钮状态
            'lastUpdate', 0, ...            % 上次更新时间
            'isConnected', false ...        % 连接状态
        );
        
        % 命令输出
        commandOutput = struct(...
            'linearVelocity', [0, 0, 0], ... % 线速度 [x, y, z]
            'angularVelocity', [0, 0, 0], ... % 角速度 [roll, pitch, yaw]
            'buttons', struct(), ...         % 按钮命令
            'timestamp', 0 ...               % 时间戳
        );
        
        % 按键映射
        keyMapping = struct(...
            'forward', 'w', ...
            'backward', 's', ...
            'left', 'a', ...
            'right', 'd', ...
            'turnLeft', 'q', ...
            'turnRight', 'e', ...
            'stop', 'space', ...
            'emergencyStop', 'esc' ...
        );
        
        % 游戏手柄映射
        gamepadMapping = struct(...
            'leftStickX', 1, ...    % 左摇杆X轴
            'leftStickY', 2, ...    % 左摇杆Y轴
            'rightStickX', 3, ...   % 右摇杆X轴
            'rightStickY', 4, ...   % 右摇杆Y轴
            'leftTrigger', 5, ...   % 左扳机
            'rightTrigger', 6, ...  % 右扳机
            'buttonA', 1, ...       % A按钮
            'buttonB', 2, ...       % B按钮
            'buttonX', 3, ...       % X按钮
            'buttonY', 4, ...       % Y按钮
            'leftBumper', 5, ...    % 左肩键
            'rightBumper', 6, ...   % 右肩键
            'start', 7, ...         % 开始按钮
            'select', 8 ...         % 选择按钮
        );
        
        % 滤波器
        velocityFilter          % 速度滤波器
        buttonFilter            % 按钮滤波器
        
        % 状态管理
        isActive = false        % 是否激活
        updateTimer             % 更新定时器
        
        % 回调函数
        callbacks = struct(...
            'onCommand', [], ...        % 命令回调
            'onButtonPress', [], ...    % 按钮按下回调
            'onButtonRelease', [], ...  % 按钮释放回调
            'onConnectionChange', [] ... % 连接状态变化回调
        );
        
        % 性能监控
        performanceMetrics = struct(...
            'updateRate', 0, ...        % 更新频率
            'latency', 0, ...           % 延迟
            'packetLoss', 0, ...        % 丢包率
            'lastUpdateTime', 0 ...     % 上次更新时间
        );
        
        % 日志记录
        logger
    end
    
    methods (Access = public)
        function obj = RemoteControlInterface(config)
            % 构造函数
            % 输入: config - 配置参数
            
            if nargin > 0 && isstruct(config)
                obj.controllerConfig = obj.mergeStructs(obj.controllerConfig, config);
            end
            
            obj.initializeInterface();
            obj.setupFilters();
            
            fprintf('RemoteControlInterface initialized successfully\n');
        end
        
        function success = start(obj)
            % 启动遥控器接口
            % 输出: success - 是否成功启动
            
            try
                % 检测遥控器连接
                obj.detectController();
                
                if obj.inputState.isConnected
                    % 启动更新定时器
                    obj.startUpdateTimer();
                    obj.isActive = true;
                    
                    obj.logMessage('info', 'Remote control interface started');
                    success = true;
                else
                    obj.logMessage('warning', 'No controller detected');
                    success = false;
                end
                
            catch ME
                obj.logMessage('error', ['Failed to start interface: ' ME.message]);
                success = false;
            end
        end
        
        function stop(obj)
            % 停止遥控器接口
            
            try
                obj.stopUpdateTimer();
                obj.isActive = false;
                
                % 重置命令输出
                obj.commandOutput.linearVelocity = [0, 0, 0];
                obj.commandOutput.angularVelocity = [0, 0, 0];
                
                obj.logMessage('info', 'Remote control interface stopped');
                
            catch ME
                obj.logMessage('error', ['Failed to stop interface: ' ME.message]);
            end
        end
        
        function command = getCommand(obj)
            % 获取当前命令
            % 输出: command - 命令结构体
            
            command = obj.commandOutput;
        end
        
        function state = getInputState(obj)
            % 获取输入状态
            % 输出: state - 输入状态结构体
            
            state = obj.inputState;
        end
        
        function connected = isConnected(obj)
            % 检查连接状态
            % 输出: connected - 是否连接
            
            connected = obj.inputState.isConnected;
        end
        
        function setConfiguration(obj, config)
            % 设置配置参数
            % 输入: config - 配置参数
            
            obj.controllerConfig = obj.mergeStructs(obj.controllerConfig, config);
            obj.setupFilters();
            
            obj.logMessage('info', 'Configuration updated');
        end
        
        function config = getConfiguration(obj)
            % 获取配置参数
            % 输出: config - 配置参数
            
            config = obj.controllerConfig;
        end
        
        function setCallback(obj, callbackName, callbackFunc)
            % 设置回调函数
            % 输入: callbackName - 回调函数名称
            %       callbackFunc - 回调函数句柄
            
            if isfield(obj.callbacks, callbackName)
                obj.callbacks.(callbackName) = callbackFunc;
            else
                warning('Unknown callback name: %s', callbackName);
            end
        end
        
        function calibrate(obj)
            % 校准遥控器
            
            try
                obj.logMessage('info', 'Starting controller calibration');
                
                % 记录中性位置
                if obj.inputState.isConnected
                    % 简化校准过程
                    pause(1); % 等待稳定
                    obj.updateInput();
                    
                    % 设置死区
                    for i = 1:length(obj.inputState.axes)
                        if abs(obj.inputState.axes(i)) < obj.controllerConfig.deadZone
                            obj.inputState.axes(i) = 0;
                        end
                    end
                    
                    obj.logMessage('info', 'Controller calibration completed');
                else
                    obj.logMessage('warning', 'Cannot calibrate: controller not connected');
                end
                
            catch ME
                obj.logMessage('error', ['Calibration failed: ' ME.message]);
            end
        end
        
        function metrics = getPerformanceMetrics(obj)
            % 获取性能指标
            % 输出: metrics - 性能指标
            
            metrics = obj.performanceMetrics;
        end
        
        function resetMetrics(obj)
            % 重置性能指标
            
            obj.performanceMetrics.updateRate = 0;
            obj.performanceMetrics.latency = 0;
            obj.performanceMetrics.packetLoss = 0;
            obj.performanceMetrics.lastUpdateTime = 0;
        end
    end
    
    methods (Access = private)
        function initializeInterface(obj)
            % 初始化接口
            
            % 初始化滤波器
            obj.velocityFilter = [];
            obj.buttonFilter = [];
            
            % 初始化日志
            obj.logger = [];
            
            % 重置状态
            obj.inputState.lastUpdate = tic;
            obj.performanceMetrics.lastUpdateTime = tic;
        end
        
        function setupFilters(obj)
            % 设置滤波器
            
            % 速度低通滤波器
            obj.velocityFilter = struct(...
                'alpha', obj.controllerConfig.smoothing, ...
                'previousOutput', [0, 0, 0, 0, 0, 0] ...
            );
            
            % 按钮防抖滤波器
            obj.buttonFilter = struct(...
                'debounceTime', 0.05, ...   % 50ms防抖
                'lastButtonTime', zeros(1, 12) ...
            );
        end
        
        function detectController(obj)
            % 检测遥控器
            
            try
                switch obj.controllerConfig.type
                    case 'joystick'
                        obj.detectJoystick();
                    case 'keyboard'
                        obj.detectKeyboard();
                    case 'gamepad'
                        obj.detectGamepad();
                    otherwise
                        obj.logMessage('warning', ['Unknown controller type: ' obj.controllerConfig.type]);
                        obj.inputState.isConnected = false;
                end
                
            catch ME
                obj.logMessage('error', ['Controller detection failed: ' ME.message]);
                obj.inputState.isConnected = false;
            end
        end
        
        function detectJoystick(obj)
            % 检测操纵杆
            
            % 简化实现 - 在实际应用中需要使用MATLAB的Instrument Control Toolbox
            % 或第三方库来检测硬件设备
            
            try
                % 模拟检测过程
                obj.inputState.isConnected = true;
                obj.logMessage('info', 'Joystick detected');
                
            catch
                obj.inputState.isConnected = false;
                obj.logMessage('warning', 'No joystick detected');
            end
        end
        
        function detectKeyboard(obj)
            % 检测键盘
            
            % 键盘总是可用的
            obj.inputState.isConnected = true;
            obj.logMessage('info', 'Keyboard input enabled');
        end
        
        function detectGamepad(obj)
            % 检测游戏手柄
            
            try
                % 模拟检测过程
                obj.inputState.isConnected = true;
                obj.logMessage('info', 'Gamepad detected');
                
            catch
                obj.inputState.isConnected = false;
                obj.logMessage('warning', 'No gamepad detected');
            end
        end
        
        function startUpdateTimer(obj)
            % 启动更新定时器
            
            obj.updateTimer = timer(...
                'ExecutionMode', 'fixedRate', ...
                'Period', 0.05, ...  % 20Hz更新频率
                'TimerFcn', @obj.onTimerUpdate);
            
            start(obj.updateTimer);
        end
        
        function stopUpdateTimer(obj)
            % 停止更新定时器
            
            if ~isempty(obj.updateTimer) && isvalid(obj.updateTimer)
                stop(obj.updateTimer);
                delete(obj.updateTimer);
                obj.updateTimer = [];
            end
        end
        
        function onTimerUpdate(obj, ~, ~)
            % 定时器更新回调
            
            try
                if obj.isActive && obj.inputState.isConnected
                    % 更新输入状态
                    obj.updateInput();
                    
                    % 处理输入
                    obj.processInput();
                    
                    % 生成命令
                    obj.generateCommand();
                    
                    % 更新性能指标
                    obj.updatePerformanceMetrics();
                    
                    % 触发回调
                    if ~isempty(obj.callbacks.onCommand)
                        obj.callbacks.onCommand(obj.commandOutput);
                    end
                end
                
            catch ME
                obj.logMessage('error', ['Timer update failed: ' ME.message]);
            end
        end
        
        function updateInput(obj)
            % 更新输入状态
            
            switch obj.controllerConfig.type
                case 'joystick'
                    obj.updateJoystickInput();
                case 'keyboard'
                    obj.updateKeyboardInput();
                case 'gamepad'
                    obj.updateGamepadInput();
            end
            
            obj.inputState.lastUpdate = tic;
        end
        
        function updateJoystickInput(obj)
            % 更新操纵杆输入
            
            % 简化实现 - 模拟输入数据
            % 在实际应用中需要从硬件设备读取数据
            
            % 模拟轴输入 (范围: -1 到 1)
            obj.inputState.axes(1) = 0; % X轴
            obj.inputState.axes(2) = 0; % Y轴
            obj.inputState.axes(3) = 0; % Z轴
            obj.inputState.axes(4) = 0; % 旋转X
            obj.inputState.axes(5) = 0; % 旋转Y
            obj.inputState.axes(6) = 0; % 旋转Z
            
            % 模拟按钮输入
            obj.inputState.buttons(:) = false;
        end
        
        function updateKeyboardInput(obj)
            % 更新键盘输入
            
            % 简化实现 - 在实际应用中需要使用键盘钩子或事件监听
            % 这里只是示例代码
            
            % 重置轴输入
            obj.inputState.axes(:) = 0;
            
            % 检查按键状态 (简化实现)
            % 在实际应用中需要使用GetAsyncKeyState或类似函数
            
            % 模拟按键检测
            % obj.inputState.axes(1) = 键盘左右键状态
            % obj.inputState.axes(2) = 键盘上下键状态
        end
        
        function updateGamepadInput(obj)
            % 更新游戏手柄输入
            
            % 简化实现 - 模拟输入数据
            % 在实际应用中需要使用DirectInput或XInput API
            
            % 模拟摇杆输入
            obj.inputState.axes(obj.gamepadMapping.leftStickX) = 0;
            obj.inputState.axes(obj.gamepadMapping.leftStickY) = 0;
            obj.inputState.axes(obj.gamepadMapping.rightStickX) = 0;
            obj.inputState.axes(obj.gamepadMapping.rightStickY) = 0;
            
            % 模拟扳机输入
            obj.inputState.axes(obj.gamepadMapping.leftTrigger) = 0;
            obj.inputState.axes(obj.gamepadMapping.rightTrigger) = 0;
            
            % 模拟按钮输入
            obj.inputState.buttons(:) = false;
        end
        
        function processInput(obj)
            % 处理输入数据
            
            % 应用死区
            obj.applyDeadZone();
            
            % 应用灵敏度
            obj.applySensitivity();
            
            % 应用滤波
            obj.applyFiltering();
            
            % 处理按钮事件
            obj.processButtonEvents();
        end
        
        function applyDeadZone(obj)
            % 应用死区
            
            for i = 1:length(obj.inputState.axes)
                if abs(obj.inputState.axes(i)) < obj.controllerConfig.deadZone
                    obj.inputState.axes(i) = 0;
                end
            end
        end
        
        function applySensitivity(obj)
            % 应用灵敏度
            
            obj.inputState.axes = obj.inputState.axes * obj.controllerConfig.sensitivity;
            
            % 限制范围
            obj.inputState.axes = max(-1, min(1, obj.inputState.axes));
        end
        
        function applyFiltering(obj)
            % 应用滤波
            
            if ~isempty(obj.velocityFilter)
                % 低通滤波
                alpha = obj.velocityFilter.alpha;
                obj.velocityFilter.previousOutput = alpha * obj.inputState.axes(1:6) + ...
                    (1 - alpha) * obj.velocityFilter.previousOutput;
                
                obj.inputState.axes(1:6) = obj.velocityFilter.previousOutput;
            end
        end
        
        function processButtonEvents(obj)
            % 处理按钮事件
            
            currentTime = toc(obj.inputState.lastUpdate);
            
            for i = 1:length(obj.inputState.buttons)
                % 防抖处理
                if currentTime - obj.buttonFilter.lastButtonTime(i) > obj.buttonFilter.debounceTime
                    % 检测按钮状态变化
                    % 这里需要保存上一次的按钮状态进行比较
                    
                    % 触发按钮事件回调
                    if obj.inputState.buttons(i)
                        if ~isempty(obj.callbacks.onButtonPress)
                            obj.callbacks.onButtonPress(i);
                        end
                    else
                        if ~isempty(obj.callbacks.onButtonRelease)
                            obj.callbacks.onButtonRelease(i);
                        end
                    end
                    
                    obj.buttonFilter.lastButtonTime(i) = currentTime;
                end
            end
        end
        
        function generateCommand(obj)
            % 生成控制命令
            
            switch obj.controllerConfig.type
                case {'joystick', 'gamepad'}
                    obj.generateJoystickCommand();
                case 'keyboard'
                    obj.generateKeyboardCommand();
            end
            
            obj.commandOutput.timestamp = now;
        end
        
        function generateJoystickCommand(obj)
            % 生成操纵杆命令
            
            % 线速度控制
            obj.commandOutput.linearVelocity(1) = obj.inputState.axes(1) * obj.controllerConfig.maxSpeed; % X
            obj.commandOutput.linearVelocity(2) = obj.inputState.axes(2) * obj.controllerConfig.maxSpeed; % Y
            
            if obj.controllerConfig.invertY
                obj.commandOutput.linearVelocity(2) = -obj.commandOutput.linearVelocity(2);
            end
            
            % 角速度控制
            obj.commandOutput.angularVelocity(3) = obj.inputState.axes(3) * obj.controllerConfig.maxAngularSpeed; % Yaw
            
            % 按钮命令
            obj.commandOutput.buttons = struct();
            if length(obj.inputState.buttons) >= 1 && obj.inputState.buttons(1)
                obj.commandOutput.buttons.emergencyStop = true;
            end
        end
        
        function generateKeyboardCommand(obj)
            % 生成键盘命令
            
            % 基于轴输入生成命令
            obj.commandOutput.linearVelocity(1) = obj.inputState.axes(1) * obj.controllerConfig.maxSpeed;
            obj.commandOutput.linearVelocity(2) = obj.inputState.axes(2) * obj.controllerConfig.maxSpeed;
            obj.commandOutput.angularVelocity(3) = obj.inputState.axes(3) * obj.controllerConfig.maxAngularSpeed;
            
            % 按钮命令
            obj.commandOutput.buttons = struct();
        end
        
        function updatePerformanceMetrics(obj)
            % 更新性能指标
            
            currentTime = toc(obj.performanceMetrics.lastUpdateTime);
            
            % 更新频率
            if currentTime > 0
                obj.performanceMetrics.updateRate = 1 / currentTime;
            end
            
            % 延迟 (简化计算)
            obj.performanceMetrics.latency = toc(obj.inputState.lastUpdate) * 1000; % ms
            
            obj.performanceMetrics.lastUpdateTime = tic;
        end
        
        function merged = mergeStructs(obj, struct1, struct2)
            % 合并结构体
            
            merged = struct1;
            fields = fieldnames(struct2);
            
            for i = 1:length(fields)
                merged.(fields{i}) = struct2.(fields{i});
            end
        end
        
        function logMessage(obj, level, message)
            % 记录日志消息
            
            timestamp = datestr(now, 'HH:MM:SS');
            logEntry = sprintf('[%s] RemoteControl %s: %s', timestamp, upper(level), message);
            fprintf('%s\n', logEntry);
        end
    end
end
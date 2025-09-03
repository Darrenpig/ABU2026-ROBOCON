classdef FuzzyController < handle
    % FuzzyController - ABU2026模糊控制器
    % 处理不确定性环境下的机器人控制决策
    
    properties (Access = private)
        % 模糊系统组件
        fuzzySystem         % 模糊推理系统
        inputVariables      % 输入变量定义
        outputVariables     % 输出变量定义
        ruleBase           % 模糊规则库
        
        % 控制参数
        controlMode        % 控制模式 ('navigation', 'obstacle_avoidance', 'cooperation')
        updateRate         % 控制更新频率 (Hz)
        
        % 输入处理
        sensorFusion       % 传感器融合
        uncertaintyModel   % 不确定性模型
        
        % 输出处理
        defuzzification    % 去模糊化方法
        outputSmoothing    % 输出平滑
        
        % 性能监控
        controlHistory     % 控制历史
        performanceMetrics % 性能指标
    end
    
    methods
        function obj = FuzzyController(controlMode)
            % 构造函数
            if nargin < 1
                controlMode = 'navigation';
            end
            
            obj.controlMode = controlMode;
            obj.updateRate = 20; % 20Hz
            
            % 初始化模糊系统
            obj.initializeFuzzySystem();
            
            % 初始化其他组件
            obj.sensorFusion = struct();
            obj.uncertaintyModel = struct();
            obj.defuzzification = 'centroid';
            obj.outputSmoothing = struct('enabled', true, 'alpha', 0.8);
            
            obj.controlHistory = {};
            obj.performanceMetrics = struct('responseTime', 0, 'stability', 0, 'accuracy', 0);
        end
        
        function controlOutput = computeControl(obj, sensorData, robotState, targetState)
            % 计算模糊控制输出
            try
                % 传感器数据融合
                fusedData = obj.fuseSensorData(sensorData);
                
                % 计算输入变量
                inputs = obj.computeInputVariables(fusedData, robotState, targetState);
                
                % 模糊推理
                fuzzyOutputs = obj.fuzzyInference(inputs);
                
                % 去模糊化
                crispOutputs = obj.defuzzify(fuzzyOutputs);
                
                % 输出平滑
                if obj.outputSmoothing.enabled
                    crispOutputs = obj.smoothOutputs(crispOutputs);
                end
                
                % 构造控制输出
                controlOutput = obj.constructControlOutput(crispOutputs, robotState);
                
                % 记录控制历史
                obj.recordControlHistory(inputs, fuzzyOutputs, controlOutput);
                
            catch ME
                warning('Fuzzy control computation failed: %s', ME.message);
                controlOutput = obj.getDefaultControl(robotState);
            end
        end
        
        function setControlMode(obj, mode)
            % 设置控制模式
            validModes = {'navigation', 'obstacle_avoidance', 'cooperation', 'hybrid'};
            if ismember(mode, validModes)
                obj.controlMode = mode;
                obj.reconfigureFuzzySystem();
            else
                error('Invalid control mode: %s', mode);
            end
        end
        
        function addRule(obj, antecedent, consequent, weight)
            % 添加模糊规则
            if nargin < 4
                weight = 1.0;
            end
            
            rule = struct('antecedent', antecedent, 'consequent', consequent, 'weight', weight);
            obj.ruleBase{end+1} = rule;
        end
        
        function removeRule(obj, ruleIndex)
            % 移除模糊规则
            if ruleIndex > 0 && ruleIndex <= length(obj.ruleBase)
                obj.ruleBase(ruleIndex) = [];
            end
        end
        
        function updateUncertaintyModel(obj, uncertaintyData)
            % 更新不确定性模型
            obj.uncertaintyModel.sensorNoise = uncertaintyData.sensorNoise;
            obj.uncertaintyModel.environmentDynamics = uncertaintyData.environmentDynamics;
            obj.uncertaintyModel.modelUncertainty = uncertaintyData.modelUncertainty;
        end
        
        function metrics = getPerformanceMetrics(obj)
            % 获取性能指标
            metrics = obj.performanceMetrics;
            
            if ~isempty(obj.controlHistory)
                % 计算响应时间
                responseTimes = [];
                for i = 1:length(obj.controlHistory)
                    if isfield(obj.controlHistory{i}, 'computationTime')
                        responseTimes(end+1) = obj.controlHistory{i}.computationTime;
                    end
                end
                metrics.responseTime = mean(responseTimes);
                
                % 计算稳定性指标
                metrics.stability = obj.calculateStability();
                
                % 计算精度指标
                metrics.accuracy = obj.calculateAccuracy();
            end
        end
        
        function reset(obj)
            % 重置控制器
            obj.controlHistory = {};
            obj.performanceMetrics = struct('responseTime', 0, 'stability', 0, 'accuracy', 0);
        end
    end
    
    methods (Access = private)
        function initializeFuzzySystem(obj)
            % 初始化模糊系统
            switch obj.controlMode
                case 'navigation'
                    obj.initializeNavigationFuzzySystem();
                case 'obstacle_avoidance'
                    obj.initializeObstacleAvoidanceFuzzySystem();
                case 'cooperation'
                    obj.initializeCooperationFuzzySystem();
                case 'hybrid'
                    obj.initializeHybridFuzzySystem();
            end
        end
        
        function initializeNavigationFuzzySystem(obj)
            % 初始化导航模糊系统
            
            % 输入变量定义
            obj.inputVariables = containers.Map();
            
            % 距离目标的距离
            distanceToGoal = struct();
            distanceToGoal.name = 'distance_to_goal';
            distanceToGoal.range = [0, 10]; % 0-10米
            distanceToGoal.mfs = containers.Map();
            distanceToGoal.mfs('very_close') = [0, 0, 0.5, 1.0];
            distanceToGoal.mfs('close') = [0.5, 1.0, 1.5, 2.0];
            distanceToGoal.mfs('medium') = [1.5, 2.5, 3.5, 4.5];
            distanceToGoal.mfs('far') = [3.5, 5.0, 7.0, 10.0];
            obj.inputVariables('distance_to_goal') = distanceToGoal;
            
            % 角度偏差
            angleError = struct();
            angleError.name = 'angle_error';
            angleError.range = [-pi, pi];
            angleError.mfs = containers.Map();
            angleError.mfs('large_left') = [-pi, -pi, -pi/2, -pi/4];
            angleError.mfs('small_left') = [-pi/2, -pi/4, -pi/8, 0];
            angleError.mfs('straight') = [-pi/8, 0, 0, pi/8];
            angleError.mfs('small_right') = [0, pi/8, pi/4, pi/2];
            angleError.mfs('large_right') = [pi/4, pi/2, pi, pi];
            obj.inputVariables('angle_error') = angleError;
            
            % 障碍物距离
            obstacleDistance = struct();
            obstacleDistance.name = 'obstacle_distance';
            obstacleDistance.range = [0, 5]; % 0-5米
            obstacleDistance.mfs = containers.Map();
            obstacleDistance.mfs('very_close') = [0, 0, 0.3, 0.5];
            obstacleDistance.mfs('close') = [0.3, 0.5, 0.8, 1.2];
            obstacleDistance.mfs('medium') = [0.8, 1.5, 2.0, 2.5];
            obstacleDistance.mfs('far') = [2.0, 3.0, 5.0, 5.0];
            obj.inputVariables('obstacle_distance') = obstacleDistance;
            
            % 输出变量定义
            obj.outputVariables = containers.Map();
            
            % 线速度
            linearVelocity = struct();
            linearVelocity.name = 'linear_velocity';
            linearVelocity.range = [0, 2.0]; % 0-2 m/s
            linearVelocity.mfs = containers.Map();
            linearVelocity.mfs('stop') = [0, 0, 0.1, 0.2];
            linearVelocity.mfs('slow') = [0.1, 0.3, 0.5, 0.7];
            linearVelocity.mfs('medium') = [0.5, 0.8, 1.0, 1.2];
            linearVelocity.mfs('fast') = [1.0, 1.5, 2.0, 2.0];
            obj.outputVariables('linear_velocity') = linearVelocity;
            
            % 角速度
            angularVelocity = struct();
            angularVelocity.name = 'angular_velocity';
            angularVelocity.range = [-2.0, 2.0]; % -2 to 2 rad/s
            angularVelocity.mfs = containers.Map();
            angularVelocity.mfs('turn_left_fast') = [-2.0, -2.0, -1.0, -0.5];
            angularVelocity.mfs('turn_left_slow') = [-1.0, -0.5, -0.2, 0];
            angularVelocity.mfs('straight') = [-0.2, 0, 0, 0.2];
            angularVelocity.mfs('turn_right_slow') = [0, 0.2, 0.5, 1.0];
            angularVelocity.mfs('turn_right_fast') = [0.5, 1.0, 2.0, 2.0];
            obj.outputVariables('angular_velocity') = angularVelocity;
            
            % 初始化规则库
            obj.initializeNavigationRules();
        end
        
        function initializeNavigationRules(obj)
            % 初始化导航规则库
            obj.ruleBase = {};
            
            % 规则1: 如果距离目标很近且角度偏差小，则慢速直行
            obj.addRule({'distance_to_goal', 'very_close', 'angle_error', 'straight'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'straight'}, 1.0);
            
            % 规则2: 如果距离目标远且角度偏差小，则快速直行
            obj.addRule({'distance_to_goal', 'far', 'angle_error', 'straight'}, ...
                       {'linear_velocity', 'fast', 'angular_velocity', 'straight'}, 1.0);
            
            % 规则3: 如果角度偏差大，则转向
            obj.addRule({'angle_error', 'large_left'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'turn_left_fast'}, 1.0);
            
            obj.addRule({'angle_error', 'large_right'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'turn_right_fast'}, 1.0);
            
            % 规则4: 如果障碍物很近，则停止或慢速
            obj.addRule({'obstacle_distance', 'very_close'}, ...
                       {'linear_velocity', 'stop', 'angular_velocity', 'straight'}, 1.0);
            
            % 规则5: 如果障碍物近且在左侧，则右转
            obj.addRule({'obstacle_distance', 'close', 'angle_error', 'small_left'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'turn_right_slow'}, 0.8);
            
            % 规则6: 如果障碍物近且在右侧，则左转
            obj.addRule({'obstacle_distance', 'close', 'angle_error', 'small_right'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'turn_left_slow'}, 0.8);
        end
        
        function initializeObstacleAvoidanceFuzzySystem(obj)
            % 初始化避障模糊系统
            % 类似于导航系统，但更注重障碍物处理
            obj.initializeNavigationFuzzySystem();
            
            % 添加额外的避障输入变量
            obstacleAngle = struct();
            obstacleAngle.name = 'obstacle_angle';
            obstacleAngle.range = [-pi, pi];
            obstacleAngle.mfs = containers.Map();
            obstacleAngle.mfs('left') = [-pi, -pi, -pi/4, 0];
            obstacleAngle.mfs('front') = [-pi/4, 0, 0, pi/4];
            obstacleAngle.mfs('right') = [0, pi/4, pi, pi];
            obj.inputVariables('obstacle_angle') = obstacleAngle;
            
            % 添加避障专用规则
            obj.addObstacleAvoidanceRules();
        end
        
        function addObstacleAvoidanceRules(obj)
            % 添加避障规则
            
            % 规则: 如果前方有障碍物，根据障碍物位置决定转向方向
            obj.addRule({'obstacle_distance', 'close', 'obstacle_angle', 'left'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'turn_right_slow'}, 0.9);
            
            obj.addRule({'obstacle_distance', 'close', 'obstacle_angle', 'right'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'turn_left_slow'}, 0.9);
            
            obj.addRule({'obstacle_distance', 'very_close', 'obstacle_angle', 'front'}, ...
                       {'linear_velocity', 'stop', 'angular_velocity', 'turn_right_fast'}, 1.0);
        end
        
        function initializeCooperationFuzzySystem(obj)
            % 初始化协同控制模糊系统
            obj.initializeNavigationFuzzySystem();
            
            % 添加协同相关输入变量
            partnerDistance = struct();
            partnerDistance.name = 'partner_distance';
            partnerDistance.range = [0, 10];
            partnerDistance.mfs = containers.Map();
            partnerDistance.mfs('too_close') = [0, 0, 1.0, 2.0];
            partnerDistance.mfs('optimal') = [1.5, 2.5, 3.5, 4.5];
            partnerDistance.mfs('too_far') = [4.0, 6.0, 10.0, 10.0];
            obj.inputVariables('partner_distance') = partnerDistance;
            
            % 添加协同规则
            obj.addCooperationRules();
        end
        
        function addCooperationRules(obj)
            % 添加协同规则
            
            % 规则: 保持与伙伴机器人的适当距离
            obj.addRule({'partner_distance', 'too_close'}, ...
                       {'linear_velocity', 'slow', 'angular_velocity', 'straight'}, 0.8);
            
            obj.addRule({'partner_distance', 'too_far'}, ...
                       {'linear_velocity', 'medium', 'angular_velocity', 'straight'}, 0.8);
            
            obj.addRule({'partner_distance', 'optimal'}, ...
                       {'linear_velocity', 'medium', 'angular_velocity', 'straight'}, 1.0);
        end
        
        function initializeHybridFuzzySystem(obj)
            % 初始化混合模糊系统
            obj.initializeNavigationFuzzySystem();
            obj.addObstacleAvoidanceRules();
            obj.addCooperationRules();
        end
        
        function reconfigureFuzzySystem(obj)
            % 重新配置模糊系统
            obj.initializeFuzzySystem();
        end
        
        function fusedData = fuseSensorData(obj, sensorData)
            % 传感器数据融合
            fusedData = struct();
            
            % 激光雷达数据处理
            if isfield(sensorData, 'lidar')
                fusedData.obstacleDistance = min(sensorData.lidar.ranges);
                fusedData.obstacleAngle = obj.calculateObstacleAngle(sensorData.lidar);
            end
            
            % IMU数据处理
            if isfield(sensorData, 'imu')
                fusedData.orientation = sensorData.imu.orientation;
                fusedData.angularVelocity = sensorData.imu.angularVelocity;
            end
            
            % 摄像头数据处理
            if isfield(sensorData, 'camera')
                fusedData.visualObstacles = sensorData.camera.obstacles;
            end
            
            % 不确定性处理
            fusedData = obj.handleUncertainty(fusedData);
        end
        
        function inputs = computeInputVariables(obj, fusedData, robotState, targetState)
            % 计算输入变量
            inputs = struct();
            
            % 计算距离目标的距离
            if isfield(targetState, 'position')
                dx = targetState.position.x - robotState.position.x;
                dy = targetState.position.y - robotState.position.y;
                inputs.distance_to_goal = sqrt(dx^2 + dy^2);
                
                % 计算角度偏差
                targetAngle = atan2(dy, dx);
                inputs.angle_error = obj.normalizeAngle(targetAngle - robotState.position.theta);
            end
            
            % 障碍物信息
            if isfield(fusedData, 'obstacleDistance')
                inputs.obstacle_distance = fusedData.obstacleDistance;
            end
            
            if isfield(fusedData, 'obstacleAngle')
                inputs.obstacle_angle = fusedData.obstacleAngle;
            end
            
            % 伙伴机器人信息（如果有）
            if isfield(fusedData, 'partnerDistance')
                inputs.partner_distance = fusedData.partnerDistance;
            end
        end
        
        function fuzzyOutputs = fuzzyInference(obj, inputs)
            % 模糊推理
            fuzzyOutputs = struct();
            
            % 初始化输出变量
            outputVarNames = keys(obj.outputVariables);
            for i = 1:length(outputVarNames)
                varName = outputVarNames{i};
                outputVar = obj.outputVariables(varName);
                mfNames = keys(outputVar.mfs);
                
                fuzzyOutputs.(varName) = containers.Map();
                for j = 1:length(mfNames)
                    fuzzyOutputs.(varName)(mfNames{j}) = 0;
                end
            end
            
            % 应用模糊规则
            for i = 1:length(obj.ruleBase)
                rule = obj.ruleBase{i};
                
                % 计算前件的激活度
                antecedentActivation = obj.evaluateAntecedent(rule.antecedent, inputs);
                
                % 应用后件
                if antecedentActivation > 0
                    obj.applyConsequent(rule.consequent, antecedentActivation * rule.weight, fuzzyOutputs);
                end
            end
        end
        
        function activation = evaluateAntecedent(obj, antecedent, inputs)
            % 评估规则前件
            activation = 1.0;
            
            % 解析前件条件
            for i = 1:2:length(antecedent)
                varName = antecedent{i};
                mfName = antecedent{i+1};
                
                if isfield(inputs, varName) && obj.inputVariables.isKey(varName)
                    inputVar = obj.inputVariables(varName);
                    if inputVar.mfs.isKey(mfName)
                        mf = inputVar.mfs(mfName);
                        membershipValue = obj.evaluateMembershipFunction(mf, inputs.(varName));
                        activation = min(activation, membershipValue); % AND操作
                    end
                end
            end
        end
        
        function applyConsequent(obj, consequent, activation, fuzzyOutputs)
            % 应用规则后件
            for i = 1:2:length(consequent)
                varName = consequent{i};
                mfName = consequent{i+1};
                
                if fuzzyOutputs.isKey(varName)
                    currentValue = fuzzyOutputs.(varName)(mfName);
                    newValue = max(currentValue, activation); % OR操作
                    fuzzyOutputs.(varName)(mfName) = newValue;
                end
            end
        end
        
        function membership = evaluateMembershipFunction(obj, mf, value)
            % 评估隶属函数
            % 使用梯形隶属函数
            a = mf(1); b = mf(2); c = mf(3); d = mf(4);
            
            if value <= a || value >= d
                membership = 0;
            elseif value >= b && value <= c
                membership = 1;
            elseif value > a && value < b
                membership = (value - a) / (b - a);
            elseif value > c && value < d
                membership = (d - value) / (d - c);
            else
                membership = 0;
            end
        end
        
        function crispOutputs = defuzzify(obj, fuzzyOutputs)
            % 去模糊化
            crispOutputs = struct();
            
            outputVarNames = keys(fuzzyOutputs);
            for i = 1:length(outputVarNames)
                varName = outputVarNames{i};
                outputVar = obj.outputVariables(varName);
                
                % 使用重心法去模糊化
                crispOutputs.(varName) = obj.centroidDefuzzification(fuzzyOutputs.(varName), outputVar);
            end
        end
        
        function crispValue = centroidDefuzzification(obj, fuzzySet, outputVar)
            % 重心法去模糊化
            numerator = 0;
            denominator = 0;
            
            mfNames = keys(fuzzySet);
            for i = 1:length(mfNames)
                mfName = mfNames{i};
                activation = fuzzySet(mfName);
                
                if activation > 0 && outputVar.mfs.isKey(mfName)
                    mf = outputVar.mfs(mfName);
                    centroid = (mf(2) + mf(3)) / 2; % 梯形中心
                    
                    numerator = numerator + activation * centroid;
                    denominator = denominator + activation;
                end
            end
            
            if denominator > 0
                crispValue = numerator / denominator;
            else
                % 默认值
                crispValue = (outputVar.range(1) + outputVar.range(2)) / 2;
            end
        end
        
        function smoothedOutputs = smoothOutputs(obj, crispOutputs)
            % 输出平滑
            smoothedOutputs = crispOutputs;
            
            if ~isempty(obj.controlHistory)
                lastOutput = obj.controlHistory{end}.output;
                alpha = obj.outputSmoothing.alpha;
                
                fields = fieldnames(crispOutputs);
                for i = 1:length(fields)
                    field = fields{i};
                    if isfield(lastOutput, field)
                        smoothedOutputs.(field) = alpha * lastOutput.(field) + (1 - alpha) * crispOutputs.(field);
                    end
                end
            end
        end
        
        function controlOutput = constructControlOutput(obj, crispOutputs, robotState)
            % 构造控制输出
            controlOutput = struct();
            
            % 设置速度命令
            if isfield(crispOutputs, 'linear_velocity')
                controlOutput.linearVelocity = crispOutputs.linear_velocity;
            else
                controlOutput.linearVelocity = 0;
            end
            
            if isfield(crispOutputs, 'angular_velocity')
                controlOutput.angularVelocity = crispOutputs.angular_velocity;
            else
                controlOutput.angularVelocity = 0;
            end
            
            % 安全限制
            controlOutput = obj.applySafetyLimits(controlOutput, robotState);
            
            % 添加时间戳
            controlOutput.timestamp = datetime('now');
        end
        
        function safeOutput = applySafetyLimits(obj, controlOutput, robotState)
            % 应用安全限制
            safeOutput = controlOutput;
            
            % 速度限制
            maxLinearVel = 2.0; % m/s
            maxAngularVel = 2.0; % rad/s
            
            safeOutput.linearVelocity = max(-maxLinearVel, min(maxLinearVel, safeOutput.linearVelocity));
            safeOutput.angularVelocity = max(-maxAngularVel, min(maxAngularVel, safeOutput.angularVelocity));
            
            % 加速度限制
            if ~isempty(obj.controlHistory)
                lastOutput = obj.controlHistory{end}.output;
                dt = 1 / obj.updateRate;
                
                maxLinearAccel = 1.0; % m/s^2
                maxAngularAccel = 1.0; % rad/s^2
                
                linearAccel = (safeOutput.linearVelocity - lastOutput.linearVelocity) / dt;
                angularAccel = (safeOutput.angularVelocity - lastOutput.angularVelocity) / dt;
                
                if abs(linearAccel) > maxLinearAccel
                    safeOutput.linearVelocity = lastOutput.linearVelocity + sign(linearAccel) * maxLinearAccel * dt;
                end
                
                if abs(angularAccel) > maxAngularAccel
                    safeOutput.angularVelocity = lastOutput.angularVelocity + sign(angularAccel) * maxAngularAccel * dt;
                end
            end
        end
        
        function recordControlHistory(obj, inputs, fuzzyOutputs, controlOutput)
            % 记录控制历史
            record = struct();
            record.timestamp = datetime('now');
            record.inputs = inputs;
            record.fuzzyOutputs = fuzzyOutputs;
            record.output = controlOutput;
            record.computationTime = 0; % 需要实际测量
            
            obj.controlHistory{end+1} = record;
            
            % 限制历史记录长度
            maxHistoryLength = 1000;
            if length(obj.controlHistory) > maxHistoryLength
                obj.controlHistory(1) = [];
            end
        end
        
        function defaultControl = getDefaultControl(obj, robotState)
            % 获取默认控制输出
            defaultControl = struct();
            defaultControl.linearVelocity = 0;
            defaultControl.angularVelocity = 0;
            defaultControl.timestamp = datetime('now');
        end
        
        function angle = normalizeAngle(obj, angle)
            % 角度归一化到[-pi, pi]
            while angle > pi
                angle = angle - 2*pi;
            end
            while angle < -pi
                angle = angle + 2*pi;
            end
        end
        
        function obstacleAngle = calculateObstacleAngle(obj, lidarData)
            % 计算最近障碍物的角度
            [minDistance, minIndex] = min(lidarData.ranges);
            
            if minDistance < inf
                angleIncrement = (lidarData.angleMax - lidarData.angleMin) / length(lidarData.ranges);
                obstacleAngle = lidarData.angleMin + (minIndex - 1) * angleIncrement;
            else
                obstacleAngle = 0;
            end
        end
        
        function processedData = handleUncertainty(obj, fusedData)
            % 处理不确定性
            processedData = fusedData;
            
            % 添加噪声滤波
            if isfield(obj.uncertaintyModel, 'sensorNoise')
                % 简单的低通滤波
                alpha = 0.8;
                if isfield(processedData, 'obstacleDistance')
                    processedData.obstacleDistance = alpha * processedData.obstacleDistance;
                end
            end
        end
        
        function stability = calculateStability(obj)
            % 计算稳定性指标
            if length(obj.controlHistory) < 10
                stability = 0;
                return;
            end
            
            % 计算输出变化的方差
            outputs = [];
            for i = 1:length(obj.controlHistory)
                outputs(end+1) = obj.controlHistory{i}.output.linearVelocity;
            end
            
            stability = 1 / (1 + var(outputs));
        end
        
        function accuracy = calculateAccuracy(obj)
            % 计算精度指标
            % 这里需要根据具体应用定义精度指标
            accuracy = 0.9; % 占位符
        end
    end
end
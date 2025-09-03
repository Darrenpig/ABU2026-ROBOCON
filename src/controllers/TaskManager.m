classdef TaskManager < handle
    % TaskManager - ABU2026任务管理器
    % 管理比赛任务的创建、分配、执行和监控
    
    properties (Access = private)
        tasks               % 任务列表 (containers.Map)
        taskQueue           % 任务队列 (priority queue)
        taskHistory         % 任务历史记录
        taskTemplates       % 任务模板
        
        % 任务状态
        activeTasks         % 活动任务
        completedTasks      % 已完成任务
        failedTasks         % 失败任务
        
        % 配置参数
        maxConcurrentTasks  % 最大并发任务数
        taskTimeout         % 任务超时时间 (秒)
        retryLimit          % 重试次数限制
        
        % 统计信息
        statistics          % 任务统计
        performanceMetrics  % 性能指标
    end
    
    methods
        function obj = TaskManager()
            % 构造函数
            obj.tasks = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.taskQueue = {};
            obj.taskHistory = {};
            obj.taskTemplates = obj.initializeTaskTemplates();
            
            obj.activeTasks = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.completedTasks = {};
            obj.failedTasks = {};
            
            obj.maxConcurrentTasks = 10;
            obj.taskTimeout = 300; % 5分钟
            obj.retryLimit = 3;
            
            obj.statistics = struct('totalTasks', 0, 'completedTasks', 0, ...
                                  'failedTasks', 0, 'averageExecutionTime', 0);
            obj.performanceMetrics = struct('throughput', 0, 'successRate', 0, ...
                                          'averageWaitTime', 0);
        end
        
        function taskId = createTask(obj, taskType, parameters)
            % 创建新任务
            try
                % 生成唯一任务ID
                taskId = obj.generateTaskId();
                
                % 从模板创建任务
                if obj.taskTemplates.isKey(taskType)
                    template = obj.taskTemplates(taskType);
                    task = obj.createTaskFromTemplate(template, parameters);
                else
                    % 创建自定义任务
                    task = obj.createCustomTask(taskType, parameters);
                end
                
                % 设置任务基本信息
                task.id = taskId;
                task.type = taskType;
                task.status = 'created';
                task.createTime = datetime('now');
                task.priority = obj.calculateTaskPriority(task);
                task.retryCount = 0;
                task.maxRetries = obj.retryLimit;
                
                % 存储任务
                obj.tasks(taskId) = task;
                obj.statistics.totalTasks = obj.statistics.totalTasks + 1;
                
            catch ME
                warning('Failed to create task: %s', ME.message);
                taskId = '';
            end
        end
        
        function success = scheduleTask(obj, taskId, scheduledTime)
            % 调度任务
            try
                if ~obj.tasks.isKey(taskId)
                    warning('Task %s not found', taskId);
                    success = false;
                    return;
                end
                
                task = obj.tasks(taskId);
                
                % 检查任务状态
                if ~strcmp(task.status, 'created')
                    warning('Task %s cannot be scheduled (status: %s)', taskId, task.status);
                    success = false;
                    return;
                end
                
                % 设置调度时间
                if nargin < 3
                    scheduledTime = datetime('now');
                end
                
                task.scheduledTime = scheduledTime;
                task.status = 'scheduled';
                
                % 添加到任务队列
                obj.addToQueue(task);
                obj.tasks(taskId) = task;
                
                success = true;
                
            catch ME
                warning('Failed to schedule task: %s', ME.message);
                success = false;
            end
        end
        
        function success = executeTask(obj, taskId, robotId)
            % 执行任务
            try
                if ~obj.tasks.isKey(taskId)
                    warning('Task %s not found', taskId);
                    success = false;
                    return;
                end
                
                task = obj.tasks(taskId);
                
                % 检查并发任务限制
                if obj.activeTasks.Count >= obj.maxConcurrentTasks
                    warning('Maximum concurrent tasks reached');
                    success = false;
                    return;
                end
                
                % 开始执行任务
                task.status = 'executing';
                task.assignedRobot = robotId;
                task.startTime = datetime('now');
                task.executionTimeout = task.startTime + seconds(obj.taskTimeout);
                
                % 添加到活动任务
                obj.activeTasks(taskId) = task;
                obj.tasks(taskId) = task;
                
                success = true;
                
            catch ME
                warning('Failed to execute task: %s', ME.message);
                success = false;
            end
        end
        
        function success = completeTask(obj, taskId, result)
            % 完成任务
            try
                if ~obj.tasks.isKey(taskId)
                    warning('Task %s not found', taskId);
                    success = false;
                    return;
                end
                
                task = obj.tasks(taskId);
                
                % 更新任务状态
                task.status = 'completed';
                task.endTime = datetime('now');
                task.executionTime = seconds(task.endTime - task.startTime);
                task.result = result;
                
                % 从活动任务移除
                if obj.activeTasks.isKey(taskId)
                    obj.activeTasks.remove(taskId);
                end
                
                % 添加到完成任务
                obj.completedTasks{end+1} = task;
                obj.tasks(taskId) = task;
                
                % 更新统计
                obj.statistics.completedTasks = obj.statistics.completedTasks + 1;
                obj.updatePerformanceMetrics();
                
                success = true;
                
            catch ME
                warning('Failed to complete task: %s', ME.message);
                success = false;
            end
        end
        
        function success = failTask(obj, taskId, reason)
            % 任务失败处理
            try
                if ~obj.tasks.isKey(taskId)
                    warning('Task %s not found', taskId);
                    success = false;
                    return;
                end
                
                task = obj.tasks(taskId);
                task.failureReason = reason;
                task.failureTime = datetime('now');
                
                % 检查是否需要重试
                if task.retryCount < task.maxRetries
                    success = obj.retryTask(taskId);
                else
                    % 标记为最终失败
                    task.status = 'failed';
                    task.endTime = datetime('now');
                    
                    % 从活动任务移除
                    if obj.activeTasks.isKey(taskId)
                        obj.activeTasks.remove(taskId);
                    end
                    
                    % 添加到失败任务
                    obj.failedTasks{end+1} = task;
                    obj.tasks(taskId) = task;
                    
                    % 更新统计
                    obj.statistics.failedTasks = obj.statistics.failedTasks + 1;
                    
                    success = true;
                end
                
            catch ME
                warning('Failed to handle task failure: %s', ME.message);
                success = false;
            end
        end
        
        function success = retryTask(obj, taskId)
            % 重试任务
            try
                if ~obj.tasks.isKey(taskId)
                    warning('Task %s not found', taskId);
                    success = false;
                    return;
                end
                
                task = obj.tasks(taskId);
                
                % 增加重试计数
                task.retryCount = task.retryCount + 1;
                task.status = 'retrying';
                task.retryTime = datetime('now');
                
                % 重新调度任务
                retryDelay = task.retryCount * 5; % 递增延迟
                scheduledTime = datetime('now') + seconds(retryDelay);
                
                task.scheduledTime = scheduledTime;
                task.status = 'scheduled';
                
                % 重新添加到队列
                obj.addToQueue(task);
                obj.tasks(taskId) = task;
                
                success = true;
                
            catch ME
                warning('Failed to retry task: %s', ME.message);
                success = false;
            end
        end
        
        function success = cancelTask(obj, taskId)
            % 取消任务
            try
                if ~obj.tasks.isKey(taskId)
                    warning('Task %s not found', taskId);
                    success = false;
                    return;
                end
                
                task = obj.tasks(taskId);
                
                % 更新任务状态
                task.status = 'cancelled';
                task.cancelTime = datetime('now');
                
                % 从活动任务和队列中移除
                if obj.activeTasks.isKey(taskId)
                    obj.activeTasks.remove(taskId);
                end
                obj.removeFromQueue(taskId);
                
                obj.tasks(taskId) = task;
                success = true;
                
            catch ME
                warning('Failed to cancel task: %s', ME.message);
                success = false;
            end
        end
        
        function task = getTask(obj, taskId)
            % 获取任务信息
            if obj.tasks.isKey(taskId)
                task = obj.tasks(taskId);
            else
                task = [];
                warning('Task %s not found', taskId);
            end
        end
        
        function tasks = getTasksByStatus(obj, status)
            % 根据状态获取任务列表
            tasks = {};
            taskIds = keys(obj.tasks);
            
            for i = 1:length(taskIds)
                task = obj.tasks(taskIds{i});
                if strcmp(task.status, status)
                    tasks{end+1} = task;
                end
            end
        end
        
        function tasks = getTasksByRobot(obj, robotId)
            % 获取指定机器人的任务
            tasks = {};
            taskIds = keys(obj.tasks);
            
            for i = 1:length(taskIds)
                task = obj.tasks(taskIds{i});
                if isfield(task, 'assignedRobot') && strcmp(task.assignedRobot, robotId)
                    tasks{end+1} = task;
                end
            end
        end
        
        function updateTaskStatus(obj)
            % 更新任务状态（检查超时等）
            currentTime = datetime('now');
            activeTaskIds = keys(obj.activeTasks);
            
            for i = 1:length(activeTaskIds)
                task = obj.activeTasks(activeTaskIds{i});
                
                % 检查任务超时
                if currentTime > task.executionTimeout
                    obj.failTask(activeTaskIds{i}, 'Task timeout');
                end
            end
        end
        
        function stats = getStatistics(obj)
            % 获取任务统计信息
            stats = obj.statistics;
            stats.activeTaskCount = obj.activeTasks.Count;
            stats.queuedTaskCount = length(obj.taskQueue);
            stats.successRate = stats.completedTasks / max(stats.totalTasks, 1);
            stats.failureRate = stats.failedTasks / max(stats.totalTasks, 1);
        end
        
        function metrics = getPerformanceMetrics(obj)
            % 获取性能指标
            metrics = obj.performanceMetrics;
        end
        
        function reset(obj)
            % 重置任务管理器
            obj.tasks = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.taskQueue = {};
            obj.activeTasks = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.completedTasks = {};
            obj.failedTasks = {};
            obj.statistics = struct('totalTasks', 0, 'completedTasks', 0, ...
                                  'failedTasks', 0, 'averageExecutionTime', 0);
        end
        
        function updateTaskAllocation(obj)
            % 更新任务分配
            % 检查是否有待分配的任务
            if isempty(obj.taskQueue)
                return;
            end
            
            % 获取可用的机器人（这里简化处理，实际应该从外部传入）
            % 暂时不执行具体的任务分配逻辑，避免依赖外部对象
            
            % 更新性能指标
            obj.updatePerformanceMetrics();
        end
    end
    
    methods (Access = private)
        function templates = initializeTaskTemplates(obj)
            % 初始化任务模板
            templates = containers.Map('KeyType', 'char', 'ValueType', 'any');
            
            % 导航任务模板
            navTemplate = struct();
            navTemplate.type = 'navigation';
            navTemplate.requiredParams = {'startPoint', 'endPoint'};
            navTemplate.optionalParams = {'pathType', 'avoidObstacles', 'maxSpeed'};
            navTemplate.defaultParams = struct('pathType', 'optimal', 'avoidObstacles', true, 'maxSpeed', 1.0);
            navTemplate.estimatedDuration = 60; % 秒
            navTemplate.priority = 5;
            templates('navigation') = navTemplate;
            
            % 抓取任务模板
            graspTemplate = struct();
            graspTemplate.type = 'grasp';
            graspTemplate.requiredParams = {'targetObject', 'graspType'};
            graspTemplate.optionalParams = {'approachAngle', 'graspForce'};
            graspTemplate.defaultParams = struct('approachAngle', 0, 'graspForce', 50);
            graspTemplate.estimatedDuration = 30;
            graspTemplate.priority = 7;
            templates('grasp') = graspTemplate;
            
            % 放置任务模板
            placeTemplate = struct();
            placeTemplate.type = 'place';
            placeTemplate.requiredParams = {'targetPosition', 'placeType'};
            placeTemplate.optionalParams = {'placeAngle', 'placeForce'};
            placeTemplate.defaultParams = struct('placeAngle', 0, 'placeForce', 30);
            placeTemplate.estimatedDuration = 20;
            placeTemplate.priority = 6;
            templates('place') = placeTemplate;
            
            % 巡逻任务模板
            patrolTemplate = struct();
            patrolTemplate.type = 'patrol';
            patrolTemplate.requiredParams = {'patrolArea'};
            patrolTemplate.optionalParams = {'patrolSpeed', 'patrolPattern'};
            patrolTemplate.defaultParams = struct('patrolSpeed', 0.5, 'patrolPattern', 'zigzag');
            patrolTemplate.estimatedDuration = 300;
            patrolTemplate.priority = 3;
            templates('patrol') = patrolTemplate;
            
            % 协同任务模板
            cooperationTemplate = struct();
            cooperationTemplate.type = 'cooperation';
            cooperationTemplate.requiredParams = {'partnerRobot', 'cooperationType'};
            cooperationTemplate.optionalParams = {'synchronization', 'communicationProtocol'};
            cooperationTemplate.defaultParams = struct('synchronization', true, 'communicationProtocol', 'direct');
            cooperationTemplate.estimatedDuration = 120;
            cooperationTemplate.priority = 8;
            templates('cooperation') = cooperationTemplate;
        end
        
        function task = createTaskFromTemplate(obj, template, parameters)
            % 从模板创建任务
            task = struct();
            
            % 复制模板属性
            task.type = template.type;
            task.estimatedDuration = template.estimatedDuration;
            task.priority = template.priority;
            
            % 设置参数
            task.parameters = template.defaultParams;
            
            % 覆盖提供的参数
            if isstruct(parameters)
                paramFields = fieldnames(parameters);
                for i = 1:length(paramFields)
                    task.parameters.(paramFields{i}) = parameters.(paramFields{i});
                end
            end
            
            % 验证必需参数
            for i = 1:length(template.requiredParams)
                param = template.requiredParams{i};
                if ~isfield(task.parameters, param)
                    error('Required parameter %s missing for task type %s', param, template.type);
                end
            end
        end
        
        function task = createCustomTask(obj, taskType, parameters)
            % 创建自定义任务
            task = struct();
            task.type = taskType;
            task.parameters = parameters;
            task.estimatedDuration = 60; % 默认估计时间
            task.priority = 5; % 默认优先级
        end
        
        function priority = calculateTaskPriority(obj, task)
            % 计算任务优先级
            priority = task.priority;
            
            % 根据任务类型调整优先级
            switch task.type
                case 'emergency'
                    priority = 10;
                case 'cooperation'
                    priority = 8;
                case 'grasp'
                    priority = 7;
                case 'place'
                    priority = 6;
                case 'navigation'
                    priority = 5;
                otherwise
                    priority = 3;
            end
        end
        
        function addToQueue(obj, task)
            % 添加任务到队列（按优先级排序）
            obj.taskQueue{end+1} = task;
            
            % 按优先级排序
            if length(obj.taskQueue) > 1
                priorities = zeros(1, length(obj.taskQueue));
                for i = 1:length(obj.taskQueue)
                    priorities(i) = obj.taskQueue{i}.priority;
                end
                [~, sortIdx] = sort(priorities, 'descend');
                obj.taskQueue = obj.taskQueue(sortIdx);
            end
        end
        
        function removeFromQueue(obj, taskId)
            % 从队列中移除任务
            for i = 1:length(obj.taskQueue)
                if strcmp(obj.taskQueue{i}.id, taskId)
                    obj.taskQueue(i) = [];
                    break;
                end
            end
        end
        
        function taskId = generateTaskId(obj)
            % 生成唯一任务ID
            timestamp = datestr(now, 'yyyymmddHHMMSSFFF');
            taskId = sprintf('TASK_%s_%04d', timestamp, randi(9999));
        end
        
        function updatePerformanceMetrics(obj)
            % 更新性能指标
            if ~isempty(obj.completedTasks)
                % 计算平均执行时间
                totalTime = 0;
                for i = 1:length(obj.completedTasks)
                    if isfield(obj.completedTasks{i}, 'executionTime')
                        totalTime = totalTime + obj.completedTasks{i}.executionTime;
                    end
                end
                obj.statistics.averageExecutionTime = totalTime / length(obj.completedTasks);
                
                % 计算吞吐量（任务/分钟）
                if length(obj.completedTasks) > 1
                    timeSpan = seconds(obj.completedTasks{end}.endTime - obj.completedTasks{1}.startTime);
                    obj.performanceMetrics.throughput = length(obj.completedTasks) / (timeSpan / 60);
                end
            end
            
            % 计算成功率
            obj.performanceMetrics.successRate = obj.statistics.completedTasks / max(obj.statistics.totalTasks, 1);
        end
    end
end
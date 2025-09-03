# ABU2026 用户手册

## 目录

1. [系统概述](#系统概述)
2. [安装与配置](#安装与配置)
3. [GUI界面使用指南](#gui界面使用指南)
4. [系统配置说明](#系统配置说明)
5. [操作流程](#操作流程)
6. [故障排除](#故障排除)
7. [常见问题](#常见问题)

## 系统概述

ABU2026机器人路径规划系统是专为ABU Robocon 2026竞赛设计的智能控制系统，支持单遥控+单自动协同模式的多机器人协调控制。系统提供直观的图形用户界面，让用户能够轻松控制和监控机器人的运行状态。

### 主要功能

- **实时机器人控制**: 支持手动遥控和自动导航模式
- **多机器人协调**: 同时管理多个机器人的协同作业
- **环境监控**: 实时显示环境地图和障碍物信息
- **系统状态监控**: 监控系统性能和机器人状态
- **参数配置**: 灵活的系统参数设置和调整

## 安装与配置

### 系统要求

**软件要求:**
- MATLAB R2020b 或更高版本
- Windows 10/11 或 macOS 10.15+ 或 Ubuntu 18.04+
- 推荐安装的MATLAB工具箱：
  - Robotics System Toolbox
  - Navigation Toolbox
  - Fuzzy Logic Toolbox

**硬件要求:**
- CPU: Intel i5 或 AMD Ryzen 5 以上
- 内存: 8GB RAM (推荐16GB)
- 显卡: 支持OpenGL 3.0以上
- 网络: 千兆以太网（多机器人通信）

### 安装步骤

1. **下载系统文件**
   ```bash
   git clone https://github.com/your-repo/ABU2026.git
   cd ABU2026
   ```

2. **配置MATLAB路径**
   - 打开MATLAB
   - 运行以下命令添加项目路径：
   ```matlab
   addpath(genpath('d:\Paper_dev\ABU2026'));
   savepath; % 保存路径设置
   ```

3. **运行配置脚本**
   ```matlab
   run('config/system_config.m');
   ```

4. **验证安装**
   ```matlab
   % 运行基础测试
   runAllTests();
   ```

## GUI界面使用指南

### 主控制界面 (MainControlGUI)

主控制界面是系统的核心控制台，提供系统的总体控制和状态监控功能。

#### 启动主界面

```matlab
% 启动完整系统
main();

% 或单独启动GUI
guiExample();
```

#### 界面布局

主界面分为以下几个区域：

1. **菜单栏**: 包含文件、编辑、视图、工具、帮助等菜单
2. **工具栏**: 常用功能的快捷按钮
3. **机器人状态面板**: 显示所有机器人的实时状态
4. **地图显示区域**: 显示环境地图和机器人位置
5. **控制面板**: 系统控制按钮和参数设置
6. **状态栏**: 显示系统运行状态和消息

#### 主要功能按钮

- **启动系统** (Start System): 初始化并启动整个系统
- **停止系统** (Stop System): 安全停止系统运行
- **紧急停止** (Emergency Stop): 立即停止所有机器人
- **重置系统** (Reset System): 重置系统到初始状态
- **加载地图** (Load Map): 加载环境地图文件
- **保存配置** (Save Config): 保存当前系统配置

#### 操作步骤

1. **系统启动**
   - 点击"启动系统"按钮
   - 等待系统初始化完成
   - 确认所有模块状态正常

2. **加载环境地图**
   - 点击"加载地图"按钮
   - 选择地图文件（.mat格式）
   - 确认地图加载成功

3. **添加机器人**
   - 在机器人状态面板点击"添加机器人"
   - 设置机器人ID和初始位置
   - 选择控制模式（手动/自动）

### 遥控操作界面 (RemoteControlInterface)

遥控界面提供对单个机器人的直接手动控制功能。

#### 启动遥控界面

```matlab
% 为机器人ID "robot1" 启动遥控界面
remoteGUI = RemoteControlInterface('robot1');
remoteGUI.initialize();
```

#### 界面组件

1. **方向控制区域**
   - 前进/后退按钮
   - 左转/右转按钮
   - 停止按钮

2. **速度控制**
   - 线速度滑块 (0-2 m/s)
   - 角速度滑块 (0-π rad/s)
   - 速度显示数值

3. **状态显示**
   - 机器人位置坐标
   - 当前速度
   - 连接状态
   - 电池电量（如果支持）

4. **控制模式**
   - 手动控制模式
   - 辅助控制模式
   - 安全模式开关

#### 操作方法

**基本移动控制:**
1. 使用方向按钮控制机器人移动
2. 调整速度滑块设置期望速度
3. 点击停止按钮立即停止机器人

**键盘控制:**
- W/S: 前进/后退
- A/D: 左转/右转
- 空格: 停止
- Shift: 加速模式

**安全功能:**
- 自动碰撞检测
- 通信丢失保护
- 紧急停止功能

### 监控显示界面 (MonitorDisplayGUI)

监控界面提供系统和机器人状态的实时监控功能。

#### 启动监控界面

```matlab
monitorGUI = MonitorDisplayGUI();
monitorGUI.initialize();
```

#### 监控内容

1. **机器人状态监控**
   - 位置和朝向
   - 速度和加速度
   - 任务执行状态
   - 传感器数据

2. **系统性能监控**
   - CPU使用率
   - 内存使用情况
   - 网络通信状态
   - 算法执行时间

3. **环境信息**
   - 障碍物检测结果
   - 地图更新状态
   - 传感器数据质量

4. **日志系统**
   - 系统事件日志
   - 错误和警告信息
   - 操作历史记录

#### 图表显示

- **实时曲线图**: 显示速度、位置等时间序列数据
- **状态指示器**: 用颜色表示系统各部分状态
- **进度条**: 显示任务完成进度
- **热力图**: 显示机器人活动密度

### 配置管理界面 (ConfigurationGUI)

配置界面允许用户调整系统的各种参数设置。

#### 启动配置界面

```matlab
configGUI = ConfigurationGUI();
configGUI.initialize();
```

#### 配置分类

1. **路径规划参数**
   - 全局规划算法选择
   - 局部规划算法选择
   - 规划更新频率
   - 安全距离设置

2. **多机器人协调参数**
   - 最大机器人数量
   - 通信范围设置
   - 协调策略选择
   - 冲突解决方法

3. **GUI显示参数**
   - 界面更新频率
   - 显示精度设置
   - 颜色主题选择
   - 字体大小设置

4. **系统性能参数**
   - 计算线程数
   - 内存缓存大小
   - 日志级别设置
   - 自动保存间隔

#### 参数调整方法

1. **滑块控制**: 用于连续数值参数
2. **下拉菜单**: 用于离散选项参数
3. **文本输入**: 用于精确数值输入
4. **复选框**: 用于布尔型参数

#### 配置文件管理

- **加载配置**: 从文件加载预设配置
- **保存配置**: 将当前配置保存到文件
- **重置配置**: 恢复到默认配置
- **导入/导出**: 与其他系统交换配置

### 系统状态监控 (SystemStatusMonitor)

系统状态监控提供对整个系统健康状况的实时监控。

#### 监控指标

1. **硬件状态**
   - CPU温度和使用率
   - 内存使用情况
   - 磁盘空间状态
   - 网络连接质量

2. **软件状态**
   - 各模块运行状态
   - 算法执行性能
   - 错误和异常统计
   - 系统响应时间

3. **机器人状态**
   - 连接状态
   - 电池电量
   - 传感器状态
   - 执行器状态

#### 报警系统

- **红色警告**: 严重错误，需要立即处理
- **黄色警告**: 一般警告，建议关注
- **绿色状态**: 正常运行状态
- **灰色状态**: 模块未启用或离线

## 系统配置说明

### 配置文件结构

系统配置存储在 `config/system_config.m` 文件中，采用MATLAB结构体格式：

```matlab
% 系统配置文件
function config = system_config()
    % 路径规划配置
    config.planning.global_algorithm = 'AStar';
    config.planning.local_algorithm = 'DWA';
    config.planning.update_frequency = 10; % Hz
    config.planning.safety_distance = 0.5; % meters
    
    % 多机器人配置
    config.multi_robot.max_robots = 4;
    config.multi_robot.communication_range = 10; % meters
    config.multi_robot.coordination_mode = 'SingleRemoteAuto';
    config.multi_robot.conflict_resolution = 'priority';
    
    % GUI配置
    config.gui.enable_3d_visualization = true;
    config.gui.update_rate = 30; % FPS
    config.gui.theme = 'default';
    config.gui.font_size = 12;
    
    % 系统性能配置
    config.system.max_threads = 4;
    config.system.memory_limit = 2048; % MB
    config.system.log_level = 'info';
    config.system.auto_save_interval = 300; % seconds
end
```

### 关键参数说明

#### 路径规划参数

- **global_algorithm**: 全局路径规划算法
  - 'AStar': A*算法（推荐）
  - 'RRTStar': RRT*算法
  - 'Dijkstra': Dijkstra算法

- **local_algorithm**: 局部路径规划算法
  - 'DWA': 动态窗口法（推荐）
  - 'TEB': 时间弹性带算法
  - 'VFH': 向量场直方图算法

- **update_frequency**: 路径更新频率（Hz）
  - 建议范围: 5-20 Hz
  - 过高会增加计算负担
  - 过低会影响实时性

#### 多机器人参数

- **max_robots**: 最大机器人数量
  - 建议不超过8个
  - 受系统性能限制

- **communication_range**: 通信范围（米）
  - 影响机器人间协调范围
  - 建议设置为工作区域的1/3

- **coordination_mode**: 协调模式
  - 'SingleRemoteAuto': 单遥控+单自动
  - 'MultiAuto': 多机器人自动
  - 'Centralized': 集中式控制

#### GUI参数

- **update_rate**: 界面更新频率（FPS）
  - 建议范围: 15-60 FPS
  - 影响界面流畅度和CPU使用

- **enable_3d_visualization**: 启用3D可视化
  - true: 启用3D显示（更直观但消耗更多资源）
  - false: 使用2D显示（性能更好）

### 配置优化建议

#### 性能优化配置

**高性能模式** (适用于高端硬件):
```matlab
config.planning.update_frequency = 20;
config.gui.update_rate = 60;
config.gui.enable_3d_visualization = true;
config.system.max_threads = 8;
```

**平衡模式** (适用于中等硬件):
```matlab
config.planning.update_frequency = 10;
config.gui.update_rate = 30;
config.gui.enable_3d_visualization = true;
config.system.max_threads = 4;
```

**节能模式** (适用于低端硬件):
```matlab
config.planning.update_frequency = 5;
config.gui.update_rate = 15;
config.gui.enable_3d_visualization = false;
config.system.max_threads = 2;
```

## 操作流程

### 基本操作流程

#### 1. 系统启动流程

1. **启动MATLAB**
   - 确保项目路径已添加
   - 检查必要工具箱是否安装

2. **运行系统**
   ```matlab
   main(); % 启动完整系统
   ```

3. **等待初始化**
   - 观察命令窗口的初始化信息
   - 确认所有模块加载成功

4. **验证系统状态**
   - 检查主控制界面是否正常显示
   - 确认系统状态为"就绪"

#### 2. 单机器人操作流程

1. **添加机器人**
   - 在主界面点击"添加机器人"
   - 设置机器人ID（如"robot1"）
   - 设置初始位置坐标
   - 选择控制模式（手动/自动）

2. **加载环境地图**
   - 点击"加载地图"按钮
   - 选择地图文件或创建新地图
   - 确认地图显示正确

3. **手动控制**
   - 打开遥控界面
   - 使用方向按钮或键盘控制
   - 监控机器人状态

4. **自动导航**
   - 在地图上点击目标位置
   - 系统自动规划路径
   - 机器人执行路径跟踪

#### 3. 多机器人协调流程

1. **添加多个机器人**
   - 重复添加机器人步骤
   - 确保机器人ID唯一
   - 设置不同的初始位置

2. **设置协调模式**
   - 选择一个机器人为遥控模式
   - 其他机器人设置为自动模式
   - 启用协调控制

3. **任务分配**
   - 为自动机器人分配任务
   - 设置任务优先级
   - 启动协调执行

4. **监控协调过程**
   - 观察机器人间的协调行为
   - 检查冲突检测和解决
   - 监控任务完成情况

### 高级操作流程

#### 1. 自定义地图创建

1. **创建空白地图**
   ```matlab
   map = EnvironmentMap(20, 20, 0.1); % 20x20米，0.1米分辨率
   ```

2. **添加障碍物**
   ```matlab
   map.addObstacle([5, 5], [7, 7]); % 矩形障碍物
   map.addCircularObstacle([10, 10], 1.5); % 圆形障碍物
   ```

3. **保存地图**
   ```matlab
   save('custom_map.mat', 'map');
   ```

#### 2. 算法参数调优

1. **打开配置界面**
   - 在主界面选择"工具" -> "配置"
   - 或运行 `ConfigurationGUI()`

2. **调整路径规划参数**
   - 修改安全距离
   - 调整更新频率
   - 选择合适的算法

3. **测试参数效果**
   - 运行性能测试
   - 观察路径质量
   - 记录性能指标

4. **保存优化配置**
   - 点击"保存配置"
   - 为配置文件命名

#### 3. 系统性能监控

1. **启动性能监控**
   ```matlab
   performanceTest(); % 运行性能测试
   ```

2. **分析性能数据**
   - 查看CPU和内存使用情况
   - 分析算法执行时间
   - 检查通信延迟

3. **优化系统配置**
   - 根据性能数据调整参数
   - 平衡实时性和准确性
   - 优化资源分配

## 故障排除

### 常见问题及解决方案

#### 1. 系统启动问题

**问题**: 系统启动时出现"路径未找到"错误

**解决方案**:
```matlab
% 重新添加项目路径
addpath(genpath('d:\Paper_dev\ABU2026'));
savepath;
% 重新启动系统
main();
```

**问题**: GUI界面无法正常显示

**解决方案**:
1. 检查MATLAB版本（需要R2020b以上）
2. 更新显卡驱动程序
3. 尝试关闭3D可视化：
   ```matlab
   config.gui.enable_3d_visualization = false;
   ```

#### 2. 路径规划问题

**问题**: 路径规划算法运行缓慢

**解决方案**:
1. 减小地图分辨率
2. 降低更新频率
3. 选择更快的算法（如A*替代RRT*）
4. 启用并行计算

**问题**: 无法找到可行路径

**解决方案**:
1. 检查起点和终点是否在障碍物内
2. 增加安全距离设置
3. 尝试不同的规划算法
4. 检查地图数据是否正确

#### 3. 多机器人协调问题

**问题**: 机器人间通信异常

**解决方案**:
1. 检查网络连接
2. 确认防火墙设置
3. 验证IP地址和端口配置
4. 重启通信模块：
   ```matlab
   coordinator.restartCommunication();
   ```

**问题**: 冲突检测不准确

**解决方案**:
1. 调整冲突检测阈值
2. 增加预测时间窗口
3. 检查机器人状态同步
4. 更新机器人模型参数

#### 4. 性能问题

**问题**: 系统响应缓慢

**解决方案**:
1. 关闭不必要的可视化
2. 减少日志输出级别
3. 增加系统内存
4. 优化算法参数

**问题**: 内存使用过高

**解决方案**:
1. 定期清理历史数据
2. 减少地图缓存大小
3. 限制机器人数量
4. 使用内存监控工具：
   ```matlab
   memory % 查看内存使用情况
   ```

### 调试工具

#### 1. 日志系统

启用详细日志记录：
```matlab
setDebugLevel('verbose');
main();
```

查看日志文件：
```matlab
type('logs/system.log');
```

#### 2. 性能分析

使用MATLAB性能分析器：
```matlab
profile on;
main();
profile viewer;
```

#### 3. 内存分析

监控内存使用：
```matlab
% 运行前
memory_before = memory;

% 运行系统
main();

% 运行后
memory_after = memory;
fprintf('内存使用增加: %.2f MB\n', ...
    (memory_after.MemUsedMATLAB - memory_before.MemUsedMATLAB) / 1024^2);
```

## 常见问题

### 7.1 系统启动问题

#### 问题1: 系统无法启动
**症状**: 运行main.m后系统无响应或报错
**可能原因**:
- MATLAB版本不兼容
- 缺少必需工具箱
- 路径配置错误
- 文件权限问题

**解决步骤**:
```matlab
% 1. 检查MATLAB版本
version
% 确保版本 >= R2020b

% 2. 检查工具箱安装
ver
% 确认以下工具箱已安装:
% - Robotics System Toolbox
% - Navigation Toolbox
% - Computer Vision Toolbox
% - Signal Processing Toolbox

% 3. 添加项目路径
addpath(genpath('src'));
addpath('config');
savepath;

% 4. 运行系统检查
checkSystemRequirements();
```

#### 问题2: GUI界面显示异常
**症状**: 界面元素重叠、按钮无响应、显示不完整
**解决方案**:
1. 调整屏幕分辨率至1920x1080或更高
2. 检查MATLAB图形驱动设置
3. 重置GUI布局：`resetGUILayout()`
4. 更新显卡驱动程序

### 7.2 机器人通信问题

#### 问题1: 机器人连接失败
**症状**: 无法与机器人建立通信连接
**诊断步骤**:
```matlab
% 网络连接测试
ping_result = system('ping 192.168.1.100');
if ping_result ~= 0
    disp('网络连接失败');
end

% 端口连接测试
tcp_test = testTCPConnection('192.168.1.100', 8080);
if ~tcp_test.success
    fprintf('TCP连接失败: %s\n', tcp_test.error);
end
```

**解决方案**:
1. **网络配置**:
   - 确保计算机和机器人在同一网段
   - 检查IP地址配置：`ipconfig`（Windows）或`ifconfig`（Linux/macOS）
   - 测试网络连通性：`ping <robot_ip>`

2. **防火墙设置**:
   - Windows: 允许MATLAB通过防火墙
   - Linux: `sudo ufw allow 8080/tcp`
   - 开放必要端口：8080（TCP）、8081（UDP）

3. **通信参数调整**:
   ```matlab
   % 在config/system_config.m中调整
   config.communication.timeout = 10.0;  % 增加超时时间
   config.communication.retry_count = 3;  % 设置重试次数
   config.communication.heartbeat_interval = 1.0; % 心跳间隔
   ```

#### 问题2: 通信延迟过高
**症状**: 控制指令响应缓慢，实时性差
**优化方案**:
```matlab
% 1. 启用数据压缩
config.communication.enable_compression = true;

% 2. 调整缓冲区大小
config.communication.buffer_size = 8192;

% 3. 使用UDP协议传输实时数据
config.communication.realtime_protocol = 'udp';
```

### 7.3 路径规划问题

#### 问题1: 路径规划失败
**症状**: 系统无法生成有效路径或路径不合理
**诊断工具**:
```matlab
% 路径规划诊断
diagnosis = diagnosePlanningIssue(start_pos, goal_pos, map);
fprintf('起点有效性: %s\n', diagnosis.valid_start ? '是' : '否');
fprintf('终点有效性: %s\n', diagnosis.valid_goal ? '是' : '否');
fprintf('路径可达性: %s\n', diagnosis.reachable ? '是' : '否');
fprintf('地图连通性: %.2f\n', diagnosis.connectivity);
```

**解决策略**:
1. **参数调优**:
   ```matlab
   % A*算法参数
   config.planning.astar.heuristic_weight = 1.2;
   config.planning.astar.grid_resolution = 0.05;
   
   % RRT*算法参数
   config.planning.rrt_star.max_iterations = 5000;
   config.planning.rrt_star.step_size = 0.1;
   ```

2. **地图预处理**:
   ```matlab
   % 障碍物膨胀
   processed_map = preprocessMap(raw_map, robot_radius);
   
   % 连通性检查
   if ~checkMapConnectivity(processed_map)
       warning('地图存在不连通区域');
   end
   ```

#### 问题2: 路径质量差
**症状**: 生成的路径过长、不平滑或有不必要的转弯
**优化方法**:
```matlab
% 1. 路径平滑处理
smoothed_path = smoothPath(raw_path, smoothing_factor);

% 2. 路径简化
simplified_path = simplifyPath(smoothed_path, tolerance);

% 3. 质量评估
path_quality = evaluatePathQuality(final_path);
fprintf('路径长度: %.2f米\n', path_quality.length);
fprintf('平滑度: %.2f\n', path_quality.smoothness);
fprintf('安全性: %.2f\n', path_quality.safety);
```

### 7.4 多机器人协调问题

#### 问题1: 机器人冲突
**症状**: 多个机器人发生碰撞或死锁
**预防措施**:
```matlab
% 1. 增大安全距离
config.multi_robot.safety_radius = 0.3; % 30cm安全半径

% 2. 启用冲突预测
config.multi_robot.enable_conflict_prediction = true;
config.multi_robot.prediction_horizon = 5.0; % 5秒预测

% 3. 设置优先级
setRobotPriority('robot1', 'high');
setRobotPriority('robot2', 'normal');
```

**冲突解决**:
```matlab
% 检测冲突
conflicts = detectRobotConflicts(robot_states);

% 解决冲突
for i = 1:length(conflicts)
    conflict = conflicts(i);
    solution = resolveConflict(conflict.robot1, conflict.robot2);
    applyConflictSolution(solution);
end
```

### 7.5 性能问题

#### 问题1: 系统运行缓慢
**症状**: 界面响应慢、规划时间长、CPU使用率高
**性能分析**:
```matlab
% 启动性能分析器
profile on;

% 运行系统一段时间
pause(60);

% 查看性能报告
profile viewer;
```

**优化建议**:
1. **算法优化**:
   - 使用更高效的数据结构
   - 启用并行计算：`parpool('local', 4)`
   - 减少不必要的计算

2. **内存管理**:
   ```matlab
   % 定期清理内存
   clear global;
   close all hidden;
   java.lang.System.gc();
   ```

3. **参数调整**:
   ```matlab
   % 降低更新频率
   config.gui.update_rate = 10; % 从20Hz降至10Hz
   
   % 减少历史数据保存
   config.logging.max_history = 1000;
   ```

### 7.6 错误代码参考

| 错误代码 | 描述 | 解决方案 |
|----------|------|----------|
| E001 | 系统初始化失败 | 检查MATLAB版本和工具箱 |
| E002 | 配置文件加载错误 | 检查config/system_config.m文件 |
| E003 | 机器人连接超时 | 检查网络连接和IP配置 |
| E004 | 路径规划算法错误 | 检查地图数据和算法参数 |
| E005 | GUI界面初始化失败 | 检查显示设置和权限 |
| E006 | 传感器数据异常 | 检查传感器连接和数据格式 |
| E007 | 多机器人冲突 | 调整安全参数和协调策略 |
| E008 | 内存不足 | 清理内存或增加系统内存 |
| E009 | 文件访问权限错误 | 检查文件权限设置 |
| E010 | 通信协议错误 | 检查通信参数和协议版本 |

### Q1: 如何更改机器人的控制模式？

**A**: 在主控制界面的机器人状态面板中，右键点击目标机器人，选择"更改控制模式"，然后选择"手动"或"自动"模式。

### Q2: 系统支持哪些地图格式？

**A**: 系统支持以下地图格式：
- MATLAB .mat文件（推荐）
- 图像文件（.png, .jpg, .bmp）
- 占用栅格地图（OccupancyGrid）
- 自定义XML格式

### Q3: 如何添加新的路径规划算法？

**A**: 
1. 创建新的算法类，继承自PathPlannerInterface
2. 实现必要的抽象方法
3. 将算法文件放入src/algorithms/目录
4. 在配置文件中添加算法选项

### Q4: 多机器人模式下的最大机器人数量是多少？

**A**: 理论上没有硬性限制，但建议不超过8个机器人，以确保系统性能和稳定性。实际限制取决于：
- 计算机性能
- 网络带宽
- 算法复杂度
- 环境复杂度

### Q5: 如何备份和恢复系统配置？

**A**: 
**备份配置**:
```matlab
config = loadConfiguration('config/system_config.m');
save('backup_config.mat', 'config');
```

**恢复配置**:
```matlab
load('backup_config.mat', 'config');
saveConfiguration(config, 'config/system_config.m');
```

### Q6: 系统是否支持实时视频流显示？

**A**: 是的，系统支持实时视频流显示。需要：
1. 安装Computer Vision Toolbox
2. 配置摄像头参数
3. 在监控界面启用视频显示

### Q7: 如何优化系统在低配置电脑上的性能？

**A**: 
1. 使用节能模式配置
2. 关闭3D可视化
3. 减少更新频率
4. 限制机器人数量
5. 使用简单的规划算法
6. 减小地图分辨率

### Q8: 系统是否支持离线运行？

**A**: 是的，系统可以完全离线运行。所有算法和功能都在本地实现，不需要网络连接。网络仅用于多机器人间的通信。

### Q9: 如何导出路径规划结果？

**A**: 
```matlab
% 获取规划路径
path = planner.getLastPath();

% 导出为CSV文件
writematrix(path, 'planned_path.csv');

% 导出为MAT文件
save('planned_path.mat', 'path');
```

### Q10: 系统是否支持自定义机器人模型？

**A**: 是的，系统支持自定义机器人模型。需要：
1. 定义机器人的物理参数（尺寸、质量等）
2. 实现运动学和动力学模型
3. 配置传感器参数
4. 更新控制器参数

---

**技术支持**: 如果遇到本手册未涵盖的问题，请联系技术支持团队或查阅在线文档。

**版本信息**: 本手册适用于ABU2026系统v1.0及以上版本。
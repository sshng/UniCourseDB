/*
 * Project: University Course Management System
 * File: 01_schema.sql
 * Role: Member 1 (Architect)
 * Description: Database initialization and 3NF Schema Design.
 * 包含：建库、建表、主外键约束、Check约束、字段中文注释。
 */

-- 1. 初始化数据库
-- 如果数据库存在则删除，确保每次运行都是全新的环境（开发阶段使用）
DROP DATABASE IF EXISTS UniversityCourseDB;
CREATE DATABASE UniversityCourseDB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE UniversityCourseDB;

-- ==========================================
-- Table 1: Departments (学院/系表)
-- 父表：最基础的实体
-- ==========================================
CREATE TABLE Departments (
    DeptID INT AUTO_INCREMENT PRIMARY KEY COMMENT '学院ID，主键自增',
    DeptName VARCHAR(100) NOT NULL UNIQUE COMMENT '学院名称',
    Campus VARCHAR(50) DEFAULT 'Main Campus' COMMENT '所在校区，如：沙河、学院路、杭州'
) COMMENT='学院信息表';

-- ==========================================
-- Table 2: Majors (专业表)
-- 关系：属于 Departments
-- ==========================================
CREATE TABLE Majors (
    MajorID INT AUTO_INCREMENT PRIMARY KEY COMMENT '专业ID，主键自增',
    MajorName VARCHAR(100) NOT NULL UNIQUE COMMENT '专业名称，如：电子信息',
    DeptID INT NOT NULL COMMENT '所属学院ID，外键',
    CONSTRAINT FK_Majors_Dept FOREIGN KEY (DeptID) REFERENCES Departments(DeptID)
) COMMENT='专业信息表';

-- ==========================================
-- Table 3: Students (学生表)
-- 关系：属于 Majors
-- 优化：增加 PasswordHash 用于 Member 5 的安全策略
-- ==========================================
CREATE TABLE Students (
    StudentID INT AUTO_INCREMENT PRIMARY KEY COMMENT '学号，主键',
    Name VARCHAR(50) NOT NULL COMMENT '学生姓名',
    Gender ENUM('M', 'F', 'Other') NOT NULL COMMENT '性别',
    Email VARCHAR(100) NOT NULL UNIQUE COMMENT '校园邮箱，唯一，用于登录ID',
    Phone VARCHAR(20) UNIQUE COMMENT '手机号，唯一，用于联系',
    EnrollmentYear YEAR NOT NULL COMMENT '入学年份，如：2025',
    MajorID INT NOT NULL COMMENT '所属专业ID，外键',
    CONSTRAINT FK_Students_Major FOREIGN KEY (MajorID) REFERENCES Majors(MajorID)
) COMMENT='学生基本信息表';

-- ==========================================
-- Table 4: Instructors (教师表)
-- 关系：属于 Departments
-- ==========================================
CREATE TABLE Instructors (
    InstructorID INT AUTO_INCREMENT PRIMARY KEY COMMENT '教师工号，主键',
    Name VARCHAR(50) NOT NULL COMMENT '教师姓名',
    Title VARCHAR(50) COMMENT '职称，如：教授、讲师',
    Email VARCHAR(100) NOT NULL UNIQUE COMMENT '教师邮箱',
    DeptID INT NOT NULL COMMENT '所属学院ID，外键',
    CONSTRAINT FK_Instructors_Dept FOREIGN KEY (DeptID) REFERENCES Departments(DeptID)
) COMMENT='教师基本信息表';

-- ==========================================
-- Table 5: Courses (课程表 - 核心表)
-- 包含：所有为了 Member 2,3,4 优化功能预留的字段
-- ==========================================
CREATE TABLE Courses (
    CourseID INT AUTO_INCREMENT PRIMARY KEY COMMENT '课程ID，主键',
    Title VARCHAR(100) NOT NULL COMMENT '课程名称',
    Description TEXT COMMENT '课程简介',
    Credits INT NOT NULL CHECK (Credits > 0) COMMENT '学分，必须大于0',
    CourseType ENUM('Compulsory', 'Elective') NOT NULL DEFAULT 'Elective' COMMENT '课程性质：必修/选修',
    
    -- 授课信息
    InstructorID INT NOT NULL COMMENT '授课教师ID，外键',
    Location VARCHAR(50) COMMENT '上课教室，如：教三-201',
    Semester VARCHAR(20) NOT NULL COMMENT '开课学期，如：2025-Spring',
    
    -- Member 2 优化A：时间冲突检测字段
    DayOfWeek ENUM('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun') NOT NULL COMMENT '上课星期',
    StartTime TIME NOT NULL COMMENT '上课开始时间',
    EndTime TIME NOT NULL COMMENT '上课结束时间',
    
    -- Member 3 & 4 优化C & E：并发控制与缓存字段
    Capacity INT NOT NULL CHECK (Capacity > 0) COMMENT '课程容量，最大可选人数',
    CurrentEnrollment INT DEFAULT 0 COMMENT '当前已选人数，由触发器维护的缓存',
    
    -- 业务状态控制
    Status ENUM('Open', 'Closed', 'Cancelled') DEFAULT 'Open' COMMENT '课程状态',
    Version INT DEFAULT 0 COMMENT '预留字段',

    CONSTRAINT FK_Courses_Instructor FOREIGN KEY (InstructorID) REFERENCES Instructors(InstructorID),
    -- 简单的逻辑约束：结束时间必须晚于开始时间
    CONSTRAINT CHK_Time CHECK (EndTime > StartTime)
) COMMENT='课程信息表（含排课信息）';

-- ==========================================
-- Table 6: CoursePrerequisites (先修课关联表)
-- Member 4 优化B：支持先修课校验
-- ==========================================
CREATE TABLE CoursePrerequisites (
    CourseID INT NOT NULL COMMENT '当前课程ID',
    PrereqCourseID INT NOT NULL COMMENT '需要先修的课程ID',
    PRIMARY KEY (CourseID, PrereqCourseID), -- 联合主键
    CONSTRAINT FK_Prereq_Main FOREIGN KEY (CourseID) REFERENCES Courses(CourseID),
    CONSTRAINT FK_Prereq_Pre FOREIGN KEY (PrereqCourseID) REFERENCES Courses(CourseID)
) COMMENT='先修课依赖关系表';

-- ==========================================
-- Table 7: Enrollments (选课记录表)
-- 核心业务表：连接 Student 和 Course
-- ==========================================
CREATE TABLE Enrollments (
    EnrollmentID INT AUTO_INCREMENT PRIMARY KEY COMMENT '选课记录ID',
    StudentID INT NOT NULL COMMENT '学生ID',
    CourseID INT NOT NULL COMMENT '课程ID',
    Grade DECIMAL(5, 2) CHECK (Grade >= 0 AND Grade <= 100) COMMENT '成绩，0-100分，可为空',
    EnrollmentTime DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '选课时间戳',
    
    -- 约束：同一个学生在同一个学期不能重复选同一门具体的课
    UNIQUE KEY UK_Student_Course (StudentID, CourseID),
    
    CONSTRAINT FK_Enroll_Student FOREIGN KEY (StudentID) REFERENCES Students(StudentID),
    CONSTRAINT FK_Enroll_Course FOREIGN KEY (CourseID) REFERENCES Courses(CourseID)
) COMMENT='学生选课与成绩记录表';

-- ==========================================
-- Table 8: GradeAuditLog (成绩审计日志表)
-- Member 5 优化D：安全审计
-- ==========================================
CREATE TABLE GradeAuditLog (
    AuditID INT AUTO_INCREMENT PRIMARY KEY COMMENT '审计日志ID',
    EnrollmentID INT NOT NULL COMMENT '关联的选课记录',
    OldGrade DECIMAL(5, 2) COMMENT '修改前的成绩',
    NewGrade DECIMAL(5, 2) COMMENT '修改后的成绩',
    ChangedBy VARCHAR(100) DEFAULT 'System' COMMENT '执行修改的操作员/用户',
    ChangeTime DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '修改时间',
    
    CONSTRAINT FK_Audit_Enroll FOREIGN KEY (EnrollmentID) REFERENCES Enrollments(EnrollmentID)
) COMMENT='成绩修改审计日志表';-- ==========================================
-- Table 8: GradeAuditLog (成绩审计日志表)
-- Member 5 优化D：安全审计
-- ==========================================
CREATE TABLE GradeAuditLog (
    AuditID INT AUTO_INCREMENT PRIMARY KEY COMMENT '审计日志ID',
    EnrollmentID INT NOT NULL COMMENT '关联的选课记录',
    OldGrade DECIMAL(5, 2) COMMENT '修改前的成绩',
    NewGrade DECIMAL(5, 2) COMMENT '修改后的成绩',
    ChangedBy VARCHAR(100) DEFAULT 'System' COMMENT '执行修改的操作员/用户',
    ChangeTime DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '修改时间',
    
    CONSTRAINT FK_Audit_Enroll FOREIGN KEY (EnrollmentID) REFERENCES Enrollments(EnrollmentID)
) COMMENT='成绩修改审计日志表';-- ==========================================
-- Table 7: Enrollments (选课记录表)
-- 核心业务表：连接 Student 和 Course
-- ==========================================
CREATE TABLE Enrollments (
    EnrollmentID INT AUTO_INCREMENT PRIMARY KEY COMMENT '选课记录ID',
    StudentID INT NOT NULL COMMENT '学生ID',
    CourseID INT NOT NULL COMMENT '课程ID',
    Grade DECIMAL(5, 2) CHECK (Grade >= 0 AND Grade <= 100) COMMENT '成绩，0-100分，可为空',
    EnrollmentTime DATETIME DEFAULT CURRENT_TIMESTAMP COMMENT '选课时间戳',
    
    -- 约束：同一个学生在同一个学期不能重复选同一门具体的课
    UNIQUE KEY UK_Student_Course (StudentID, CourseID),
    
    CONSTRAINT FK_Enroll_Student FOREIGN KEY (StudentID) REFERENCES Students(StudentID),
    CONSTRAINT FK_Enroll_Course FOREIGN KEY (CourseID) REFERENCES Courses(CourseID)
) COMMENT='学生选课与成绩记录表';-- ==========================================
-- Table 6: CoursePrerequisites (先修课关联表)
-- Member 4 优化B：支持先修课校验
-- ==========================================
CREATE TABLE CoursePrerequisites (
    CourseID INT NOT NULL COMMENT '当前课程ID',
    PrereqCourseID INT NOT NULL COMMENT '需要先修的课程ID',
    PRIMARY KEY (CourseID, PrereqCourseID), -- 联合主键
    CONSTRAINT FK_Prereq_Main FOREIGN KEY (CourseID) REFERENCES Courses(CourseID),
    CONSTRAINT FK_Prereq_Pre FOREIGN KEY (PrereqCourseID) REFERENCES Courses(CourseID)
) COMMENT='先修课依赖关系表';-- ==========================================
-- Table 4: Instructors (教师表)
-- 关系：属于 Departments
-- ==========================================
CREATE TABLE Instructors (
    InstructorID INT AUTO_INCREMENT PRIMARY KEY COMMENT '教师工号，主键',
    Name VARCHAR(50) NOT NULL COMMENT '教师姓名',
    Title VARCHAR(50) COMMENT '职称，如：教授、讲师',
    Email VARCHAR(100) NOT NULL UNIQUE COMMENT '教师邮箱',
    DeptID INT NOT NULL COMMENT '所属学院ID，外键',
    CONSTRAINT FK_Instructors_Dept FOREIGN KEY (DeptID) REFERENCES Departments(DeptID)
) COMMENT='教师基本信息表';-- ==========================================
-- Table 3: Students (学生表)
-- 关系：属于 Majors
-- 优化：增加 PasswordHash 用于 Member 5 的安全策略
-- ==========================================
CREATE TABLE Students (
    StudentID INT AUTO_INCREMENT PRIMARY KEY COMMENT '学号，主键',
    Name VARCHAR(50) NOT NULL COMMENT '学生姓名',
    Gender ENUM('M', 'F', 'Other') NOT NULL COMMENT '性别',
    Email VARCHAR(100) NOT NULL UNIQUE COMMENT '校园邮箱，唯一，用于登录ID',
    Phone VARCHAR(20) UNIQUE COMMENT '手机号，唯一，用于联系',
    EnrollmentYear YEAR NOT NULL COMMENT '入学年份，如：2025',
    MajorID INT NOT NULL COMMENT '所属专业ID，外键',
    CONSTRAINT FK_Students_Major FOREIGN KEY (MajorID) REFERENCES Majors(MajorID)
) COMMENT='学生基本信息表';
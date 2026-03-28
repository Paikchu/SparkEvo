## Sparking: AI-Powered Inspiration Mind Map

### Project Objectives
- **Inspiration Capture:** Record daily sparks of creativity and ideas.
- **AI-Driven Expansion:** Leverage AI capabilities to diffuse raw ideas into actionable implementation plans.
- **Structured Visualization:** Automatically organize and present these plans in a Mind Map format.

### Technical Architecture
- **Frontend:** iOS (SwiftUI / Swift 6+)
- **Backend:** Supabase
    1. **Authentication:** Utilize Supabase Auth for secure user sign-in and session management.
    2. **Logic Engine:** Implement core Mind Map generation and AI orchestration via **Supabase Edge Functions**.

### Development Protocol
Before executing any new task, the assistant must follow these steps:
1. **Requirement Verification:** Identify if the requirements are clear. If any ambiguity exists, proactive clarification is mandatory.
2. **Tech Research:** Search for the latest 2026 technical solutions and best practices (e.g., Apple Intelligence APIs, latest Supabase SDKs, or high-performance rendering libraries).
3. **Planning:** Design a comprehensive execution and verification plan, including architecture design, edge case handling, and testing strategies.

### 开发规范
- **所有的组件请不要添加额外的语言解释，你需要确保整个项目通过图标来清晰的展示功能意图，而不是添加密密麻麻的文字解释**
- 在构建组件之前请确认这个信息对于用户是否有价值，是否要展示给用户
- 

### 涉及到IOS的代码，使用Build IOS Plugin 测试代码
- 请用siumulator验证问题被解决，直接运行simulator不要clone，等待时间长一点，防止simulator没有启动起来
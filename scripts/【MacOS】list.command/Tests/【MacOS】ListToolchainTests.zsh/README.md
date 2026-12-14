# List 工具链隔离回归

从仓库根目录执行：

```zsh
/bin/zsh 'scripts/【MacOS】list.command/Tests/【MacOS】ListToolchainTests.zsh/【MacOS】ListToolchainTests.zsh' --yes
```

夹具使用替身 Homebrew 验证健康复用、缺失安装、定向重装、网络故障重试、安装后复检失败、权限失败及取消。测试也核对 `list --plain`、菜单失败状态、健康 fzf 的路径传递，以及 `tunnel` 仅在“开启共享”时准备依赖。测试写入独立临时目录，不安装软件或打开公网共享。

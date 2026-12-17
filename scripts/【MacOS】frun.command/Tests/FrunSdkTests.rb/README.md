# frun 双 SDK 设备选择测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、执行](#run)
- [二、验证范围](#coverage)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

用 [**Ruby**](https://www.ruby-lang.org/) 与 [**Minitest**](https://github.com/minitest/minitest) 在独立的临时目录执行[真实入口](../../README.md)。设备菜单使用伪终端和本机 [**fzf**](https://github.com/junegunn/fzf)。项目脚本、SDK、普通设备和鸿蒙设备数据全部来自测试夹具。

## 一、<span id="run">执行</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录执行，或把文件名改成测试脚本的完整路径。需要 `/bin/zsh`、Ruby 的 `pty` 模块、Minitest 和 `fzf`。

```shell
ruby FrunSdkTests.rb
```

## 二、<span id="coverage">验证范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 指定设备时验证完整 ID、工程内相对路径、带空格的附加参数、退出码以及嵌套工程隔离。
- 在 `JobsByPubs` 示例下验证 `--package`、中文及 `&` 路径、主工程 SDK 设备刷新和示例工作目录。
- 交互时发送真实方向键、回车和取消键，核对同名设备、鸿蒙 ID、空列表刷新、返回与重新进入。
- 两种只读模式均不调用项目脚本。非交互未指定设备时不会启动目标。

测试结束清理本次临时目录，失败返回非零。全程不下载 SDK、不修改全局配置，不代表真实设备已经完成构建或安装。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

# `【MacOS】git_behavior.zsh`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录与调用](#jobs-toc-heading-2)
- [二、验证边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：10（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

供同工程入口 source 的函数模块；不独立安装、不新增确认，调用方负责授权与实际业务。实际解释器：系统 zsh；平台前缀不替代外部依赖要求。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、目录与调用 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[实际源码](<./【MacOS】git_behavior.zsh>)提供 `jgit`。在终端直接运行 `git` 使用 PATH 上的原生 Git。运行 `jgit` 可使用 [Jobs 动态选路](../../../scripts/_lib/jobs_git_network_strategy/README.md)，默认追加仅对本次生效的 `core.quotepath=false`。可用 `JOBS_GIT_QUOTEPATH_FIX=false jgit …` 仅关闭路径显示修正。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、验证边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

在本目录只读检查原生语法：

```shell
/bin/zsh -n './【MacOS】git_behavior.zsh'
```

测试参数、临时目录和假命令边界见源码自述；source 模块不直接当安装入口运行。语法通过不等于真实环境安装、卸载或网络行为通过。覆盖及例外见配置总仓 `.项目相关报告/脚本统一审查.md`。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

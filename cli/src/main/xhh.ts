import { spawn } from 'node:child_process'
import { existsSync } from 'node:fs'
import { delimiter, join } from 'node:path'

/**
 * xhh 终端摸鱼工具：从 Tran 里弹出一个独立 cmd 窗口。
 * 与 screen-assist 不同：窗口是用户自己的交互式终端，
 * 生命周期不挂在 Tran 上（Tran 退出不回收，避免误杀用户正在用的窗口）。
 *
 * 路径解析：只使用独立安装的 xhh。多个新版 Tran 因此共用一份实现；
 * 已发布的旧版 Tran 仍由各自原有代码启动随包版本。
 * 注意两个坑（都已实测踩过）：
 * 1. start 的第一个引号参数是窗口标题，空标题 "" 必须显式给；
 * 2. Tran 是 GUI 进程没有控制台，windowsHide 下 start cmd.exe 不会创建
 *    可见窗口——必须让 start 指向一个 .cmd 文件走外壳关联打开。
 */
function resolveXhhTerminalCmd(): string | null {
  const standaloneRoots = [
    process.env.XHH_HOME,
    process.env.LOCALAPPDATA ? join(process.env.LOCALAPPDATA, 'Programs', 'xhh') : undefined,
    ...(process.env.PATH ?? '').split(delimiter)
  ].filter((root): root is string => Boolean(root))
  const standaloneCandidates = standaloneRoots.flatMap((root) => [
    join(root, 'xhh-terminal.cmd'),
    join(root, 'xhh.cmd')
  ])
  return standaloneCandidates.find(existsSync) ?? null
}

export interface LaunchXhhResult {
  ok: boolean
  error?: string
}

export function launchXhh(): LaunchXhhResult {
  const script = resolveXhhTerminalCmd()
  if (!script) {
    return {
      ok: false,
      error: '找不到 xhh。请安装到 %LOCALAPPDATA%\\Programs\\xhh，或通过 XHH_HOME/PATH 指定。'
    }
  }
  try {
    spawn('cmd.exe', ['/c', 'start', '""', script], {
      windowsHide: true,
      detached: true,
      stdio: 'ignore'
    }).unref()
    return { ok: true }
  } catch (error) {
    return { ok: false, error: error instanceof Error ? error.message : String(error) }
  }
}

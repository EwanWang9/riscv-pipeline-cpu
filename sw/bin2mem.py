#!/usr/bin/env python3
"""把小端裸二进制转换为 $readmemh 使用的 32 位十六进制字。

例：输入字节 13 00 00 00，输出一行 00000013。
输入文件从目标存储器的第 0 个字开始；地址布局由链接脚本/objcopy 保证。
仅使用 Python 标准库，不需要 pip 安装第三方库。
"""

import argparse
from pathlib import Path
import sys


def integer(text):
    """命令行整数支持十进制及 0x 前缀。"""
    try:
        return int(text, 0)
    except ValueError as exc:
        raise argparse.ArgumentTypeError(f"invalid integer: {text}") from exc


def convert(data, size_bytes, fill_word=0, require_word_aligned=False):
    """返回完整容量的 .mem 文本；容量/格式错误直接报错。"""
    if size_bytes <= 0 or size_bytes % 4 != 0:
        raise ValueError("size-bytes must be positive and divisible by 4")
    if not 0 <= fill_word <= 0xffffffff:
        raise ValueError("fill-word must fit in 32 bits")
    if len(data) > size_bytes:
        raise ValueError(f"input is {len(data)} bytes, capacity is {size_bytes}")
    if require_word_aligned and len(data) % 4 != 0:
        raise ValueError("instruction binary length must be divisible by 4")

    # 最后一个不完整的数据字用 0 补齐；之后整字按 fill_word 填充。
    used = (len(data) + 3) // 4 * 4
    payload = data + bytes(used - len(data))
    words = [f"{int.from_bytes(payload[i:i + 4], 'little'):08x}\n"
             for i in range(0, used, 4)]
    words.extend([f"{fill_word:08x}\n"] * ((size_bytes - used) // 4))
    return "".join(words)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="objcopy 生成的 .bin")
    parser.add_argument("output", type=Path, help="输出 .mem")
    parser.add_argument("--size-bytes", type=integer, default=16384,
                        help="存储器容量（字节），默认 16384")
    parser.add_argument("--fill-word", type=integer, default=0,
                        help="未使用整字的填充值，默认 0")
    parser.add_argument("--require-word-aligned", action="store_true",
                        help="指令二进制长度必须是 4 的倍数")
    args = parser.parse_args()

    try:
        if args.input.resolve() == args.output.resolve():
            raise ValueError("input and output must be different files")
        data = args.input.read_bytes()
        output = convert(data, args.size_bytes, args.fill_word,
                         args.require_word_aligned)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        # 先写临时文件再替换，避免转换失败留下半份 .mem。
        temporary = args.output.with_name(args.output.name + ".tmp")
        try:
            temporary.write_text(output, encoding="ascii", newline="\n")
            temporary.replace(args.output)
        finally:
            temporary.unlink(missing_ok=True)
    except (OSError, ValueError) as exc:
        print(f"bin2mem: {exc}", file=sys.stderr)
        return 1

    print(f"{args.output}: {len(data)} input bytes, "
          f"{args.size_bytes // 4} words, fill={args.fill_word:08x}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

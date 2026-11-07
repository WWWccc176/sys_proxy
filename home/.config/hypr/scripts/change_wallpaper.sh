##!/bin/bash
#
## 定义你的壁纸图库路径
#DIR="$HOME/Pictures/DeskTop"
#
## 在这个文件夹里随机挑选一张 jpg 或 png 图片
#IMG=$(find "$DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | shuf -n 1)
#
## 如果文件夹里没图片，就直接退出，防止报错
#if [ -z "$IMG" ]; then
#  exit 1
#fi
#
## 使用 awww 切换壁纸，并加上炫酷的转场动画！
## 这里的设定是：从你当前鼠标指针的位置，向外扩散新壁纸，动画持续 1.5 秒
#awww img "$IMG" \
#  --transition-type grow \
#  --transition-pos "$(hyprctl cursorpos)" \
#  --transition-duration 1.5 \
#  --transition-fps 80
#!/bin/bash

# 壁纸图库路径
DIR="$HOME/Pictures/DeskTop"

# 记录当前壁纸序号的文件
STATE_FILE="$HOME/.cache/current_wallpaper_index"

# 确保 cache 目录存在
mkdir -p "$HOME/.cache"

# 按文件名顺序读取所有图片
mapfile -t IMAGES < <(
  find "$DIR" -type f \( \
    -iname "*.jpg" -o \
    -iname "*.jpeg" -o \
    -iname "*.png" -o \
    -iname "*.webp" \
    \) | sort -V
)

# 图片数量
COUNT=${#IMAGES[@]}

# 如果没有图片，直接退出
if [ "$COUNT" -eq 0 ]; then
  exit 1
fi

# 读取上一次的序号；如果没有记录，就从 0 开始
if [ -f "$STATE_FILE" ]; then
  INDEX=$(cat "$STATE_FILE")
else
  INDEX=0
fi

# 防止序号异常
if ! [[ "$INDEX" =~ ^[0-9]+$ ]]; then
  INDEX=0
fi

# 如果序号超过图片数量，重置为 0
if [ "$INDEX" -ge "$COUNT" ]; then
  INDEX=0
fi

# 当前要切换的图片
IMG="${IMAGES[$INDEX]}"

# 计算下一次的序号
NEXT_INDEX=$(((INDEX + 1) % COUNT))
echo "$NEXT_INDEX" >"$STATE_FILE"

# 使用 awww 切换壁纸
awww img "$IMG" \
  --transition-type grow \
  --transition-pos "$(hyprctl cursorpos)" \
  --transition-duration 1.5 \
  --transition-fps 80

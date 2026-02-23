#!/usr/bin/env bash

# =========================
# CONFIG
# =========================
IMAGES="/mnt/hdd/fonditos"
VIDEOS="/mnt/hdd/fondos_animados"
CACHE="$HOME/.cache/wallpaper-thumbs"
CACHE_VIDEOS="$HOME/.cache/wallpaper-thumbs/videos"
ROFI_THEME="$HOME/.config/rofi/wallpaper-selector.rasi"
MONITORS=("HDMI-A-1" "eDP-1")

# Ruta de iconos (pon tus propias imágenes aquí)
ICONS_DIR="$HOME/.config/fondos/icons"

mkdir -p "$CACHE"
mkdir -p "$CACHE_VIDEOS"
mkdir -p "$ICONS_DIR"

# =========================
# UTILS
# =========================
ensure_swww() {
    pgrep -f "swww-daemon.*wallpaper-normal" >/dev/null || swww-daemon --namespace wallpaper-normal &
    pgrep -f "swww-daemon.*wallpaper-backdrop" >/dev/null || swww-daemon --namespace wallpaper-backdrop &
    sleep 0.5
}

kill_mpvpaper() {
    local monitor="$1"
    pgrep -af "mpvpaper.*$monitor" | awk '{print $1}' | xargs -r kill
}

# =========================
# SELECTORES
# =========================

select_image() {
    local prompt="$1"
    
    find "$IMAGES" -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' -o -iname '*.webp' \) | while read -r img; do
        name="$(basename "$img")"
        thumb="$CACHE/$name"
        
        if [[ ! -f "$thumb" ]]; then
            convert "$img" -resize 400x400^ -gravity center -extent 400x400 "$thumb" 2>/dev/null
        fi
        
        if [[ -f "$thumb" ]]; then
            echo -en "$img\x00icon\x1f$thumb\n"
        fi
    done | rofi -dmenu -i -p "$prompt" -theme "$ROFI_THEME"
}

select_video() {
    local prompt="$1"
    
    find "$VIDEOS" -type f \( -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \) | while read -r vid; do
        name="$(basename "$vid")"
        thumb="$CACHE_VIDEOS/${name%.*}.jpg"
        
        if [[ ! -f "$thumb" ]]; then
            ffmpeg -i "$vid" -ss 00:00:01 -vframes 1 -vf scale=400:400 "$thumb" 2>/dev/null
        fi
        
        if [[ -f "$thumb" ]]; then
            echo -en "$vid\x00icon\x1f$thumb\n"
        fi
    done | rofi -dmenu -i -p "$prompt" -theme "$ROFI_THEME"
}

# Selector con IMÁGENES como iconos
select_normal_type() {
    local monitor="$1"
    {
        echo -en "Nada\x00icon\x1f$ICONS_DIR/nada.png\n"
        echo -en "Imagen\x00icon\x1f$ICONS_DIR/imagen.png\n"
        echo -en "Video (sin audio)\x00icon\x1f$ICONS_DIR/video-mute.png\n"
        echo -en "Video (con audio)\x00icon\x1f$ICONS_DIR/video-sound.png\n"
    } | rofi -dmenu -i -p "Fondo Normal ($monitor)" -theme "$ROFI_THEME"
}

select_backdrop_type() {
    local monitor="$1"
    {
        echo -en "Nada\x00icon\x1f$ICONS_DIR/nada.png\n"
        echo -en "Imagen\x00icon\x1f$ICONS_DIR/imagen.png\n"
        echo -en "Imagen Difuminada\x00icon\x1f$ICONS_DIR/blur.png\n"
        echo -en "Igual que Normal (blur)\x00icon\x1f$ICONS_DIR/blur.png\n"
    } | rofi -dmenu -i -p "Fondo Overview ($monitor)" -theme "$ROFI_THEME"
}

# =========================
# APPLY
# =========================

set_image_normal() {
    local monitor="$1"
    local img="$2"
    kill_mpvpaper "$monitor"
    
    swww img "$img" \
        --namespace wallpaper-normal \
        --outputs "$monitor" \
        --transition-type wipe \
        --transition-angle 30 \
        --transition-duration 1.5 \
        --transition-fps 60
}

set_video_normal() {
    local monitor="$1"
    local video="$2"
    local with_audio="$3"
    kill_mpvpaper "$monitor"
    
    if [[ "$with_audio" == "true" ]]; then
        mpvpaper --fork --layer background --mpv-options "--loop-playlist --hwdec=auto" "$monitor" "$video"
    else
        mpvpaper --fork --layer background --mpv-options "--loop-playlist --no-audio --hwdec=auto" "$monitor" "$video"
    fi
}

set_image_backdrop() {
    local monitor="$1"
    local img="$2"
    
    swww img "$img" \
        --namespace wallpaper-backdrop \
        --outputs "$monitor" \
        --transition-type wipe \
        --transition-angle 30 \
        --transition-duration 1.5 \
        --transition-fps 60
}

set_image_backdrop_blur() {
    local monitor="$1"
    local img="$2"
    local blur_img="$CACHE/backdrop_blur_$(basename "$img")"
    
    if [[ ! -f "$blur_img" ]]; then
        convert "$img" -blur 0x8 -modulate 80 "$blur_img" 2>/dev/null
    fi
    
    swww img "$blur_img" \
        --namespace wallpaper-backdrop \
        --outputs "$monitor" \
        --transition-type wipe \
        --transition-angle 30 \
        --transition-duration 1.5 \
        --transition-fps 60
}

# =========================
# MAIN
# =========================

ensure_swww
ULTIMA_IMAGEN=""

for monitor in "${MONITORS[@]}"; do
    choice_normal=$(select_normal_type "$monitor")
    
    case "$choice_normal" in
        "Imagen")
            img=$(select_image "Selecciona wallpaper")
            if [[ -n "$img" ]]; then
                set_image_normal "$monitor" "$img"
                ULTIMA_IMAGEN="$img"
            fi
            ;;
        "Video (sin audio)")
            vid=$(select_video "Video sin audio")
            [[ -n "$vid" ]] && set_video_normal "$monitor" "$vid" "false"
            ;;
        "Video (con audio)")
            vid=$(select_video "Video con audio")
            [[ -n "$vid" ]] && set_video_normal "$monitor" "$vid" "true"
            ;;
    esac
    
    choice_backdrop=$(select_backdrop_type "$monitor")
    
    case "$choice_backdrop" in
        "Imagen")
            img=$(select_image "Wallpaper Overview")
            [[ -n "$img" ]] && set_image_backdrop "$monitor" "$img"
            ;;
        "Imagen Difuminada")
            img=$(select_image "Wallpaper Blur")
            [[ -n "$img" ]] && set_image_backdrop_blur "$monitor" "$img"
            ;;
        "Igual que Normal (blur)")
            if [[ -n "$ULTIMA_IMAGEN" ]]; then
                set_image_backdrop_blur "$monitor" "$ULTIMA_IMAGEN"
            fi
            ;;
    esac
done

if [[ -n "$ULTIMA_IMAGEN" ]]; then
    wal -i "$ULTIMA_IMAGEN" -n -q
    pkill -SIGUSR2 waybar 2>/dev/null
    niri msg action reload-config 2>/dev/null
fi

notify-send "Fondos aplicados" "Normal y Overview configurados"

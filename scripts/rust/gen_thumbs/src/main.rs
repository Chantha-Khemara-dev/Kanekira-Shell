//! Generate cached lightweight JPEG thumbnails for large static wallpapers.
//! Rust core replacing gen_thumbs.py (backup: gen_thumbs.py.bak).
//! Same CLI (src_dir cache_dir), same 400x240 cover-crop JPEG q82 output,
//! same MD5 cache keys and thumbs_map.json, so WallpaperPicker is unchanged
//! apart from the program path. Decoding/resizing happens in-process
//! (no per-file magick/ffmpeg spawn).

use image::ImageDecoder;
use std::collections::BTreeMap;
use std::fs;
use std::io::BufWriter;
use std::path::{Component, Path, PathBuf};
use std::time::UNIX_EPOCH;

const IMAGE_EXTS: [&str; 5] = [".jpg", ".jpeg", ".png", ".webp", ".bmp"];
const MIN_BYTES_FOR_THUMB: u64 = 250 * 1024; // 250 KB
const THUMB_W: u32 = 400;
const THUMB_H: u32 = 240;

fn absolutize(p: &Path) -> PathBuf {
    let joined = if p.is_absolute() {
        p.to_path_buf()
    } else {
        std::env::current_dir().unwrap_or_else(|_| PathBuf::from(".")).join(p)
    };
    let mut out = PathBuf::new();
    for c in joined.components() {
        match c {
            Component::CurDir => {}
            Component::ParentDir => { out.pop(); }
            other => out.push(other.as_os_str()),
        }
    }
    out
}

fn md5_key(path: &Path, mtime_ns: u128, size: u64) -> String {
    let s = format!("{}:{}:{}", path.display(), mtime_ns, size);
    let d = md5::compute(s.as_bytes());
    let hex: String = d.0.iter().map(|b| format!("{:02x}", b)).collect();
    hex[..16].to_string()
}

fn decode_first(src: &Path) -> Option<image::DynamicImage> {
    let reader = image::ImageReader::open(src).ok()?.with_guessed_format().ok()?;
    let mut decoder = reader.into_decoder().ok()?;
    let orient = decoder.orientation().ok();
    let mut img = image::DynamicImage::from_decoder(decoder).ok()?;
    if let Some(o) = orient {
        img.apply_orientation(o);
    }
    Some(img)
}

fn make_thumb(src: &Path, dst: &Path) -> bool {
    if dst.is_file() && fs::metadata(dst).map(|m| m.len() > 0).unwrap_or(false) {
        return true;
    }
    let tmp = PathBuf::from(format!("{}.tmp.{}", dst.display(), std::process::id()));
    let ok = (|| -> bool {
        let img = match decode_first(src) {
            Some(i) => i,
            None => return false,
        };
        let (w, h) = (img.width(), img.height());
        if w == 0 || h == 0 { return false; }
        // magick -thumbnail 400x240^ + center extent: scale to cover, center-crop.
        let scale = (THUMB_W as f32 / w as f32).max(THUMB_H as f32 / h as f32);
        let nw = ((w as f32 * scale).round() as u32).max(THUMB_W);
        let nh = ((h as f32 * scale).round() as u32).max(THUMB_H);
        let resized = if nw != w || nh != h {
            img.resize_exact(nw, nh, image::imageops::FilterType::Triangle)
        } else {
            img
        };
        let x = (nw - THUMB_W) / 2;
        let y = (nh - THUMB_H) / 2;
        let cropped = resized.crop_imm(x, y, THUMB_W, THUMB_H);
        let rgb = cropped.to_rgb8();
        let file = match fs::File::create(&tmp) {
            Ok(f) => f,
            Err(_) => return false,
        };
        let writer = BufWriter::new(file);
        let mut enc = image::codecs::jpeg::JpegEncoder::new_with_quality(writer, 82);
        enc.encode_image(&rgb).is_ok()
    })();
    if ok && fs::metadata(&tmp).map(|m| m.len() > 0).unwrap_or(false) {
        let _ = fs::rename(&tmp, dst);
        return true;
    }
    let _ = fs::remove_file(&tmp);
    false
}

fn main() {
    let argv: Vec<String> = std::env::args().collect();
    if argv.len() < 3 {
        std::process::exit(1);
    }
    let src_dir = absolutize(Path::new(&argv[1]));
    let cache_dir = absolutize(Path::new(&argv[2]));
    if !src_dir.is_dir() {
        println!("{{}}");
        return;
    }
    let thumbs_dir = cache_dir.join("thumbs");
    let _ = fs::create_dir_all(&thumbs_dir);

    let mut entries: Vec<PathBuf> = Vec::new();
    if let Ok(rd) = fs::read_dir(&src_dir) {
        for e in rd.flatten() {
            let p = e.path();
            if p.is_file() {
                entries.push(p);
            }
        }
    }
    entries.sort_by(|a, b| a.file_name().cmp(&b.file_name()));

    let mut mapping: BTreeMap<String, String> = BTreeMap::new();
    let mut tasks: Vec<(PathBuf, PathBuf)> = Vec::new();
    for entry in &entries {
        let ext = entry.extension()
            .and_then(|e| e.to_str())
            .unwrap_or("")
            .to_lowercase();
        if !IMAGE_EXTS.contains(&format!(".{}", ext).as_str()) {
            continue;
        }
        let meta = match fs::metadata(entry) {
            Ok(m) => m,
            Err(_) => continue,
        };
        if meta.len() < MIN_BYTES_FOR_THUMB {
            continue;
        }
        let mtime_ns = meta.modified().ok()
            .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let key = md5_key(entry, mtime_ns, meta.len());
        let dst = thumbs_dir.join(format!("{}.jpg", key));
        if dst.is_file() && fs::metadata(&dst).map(|m| m.len() > 0).unwrap_or(false) {
            mapping.insert(
                entry.display().to_string(),
                format!("file://{}", dst.display()),
            );
        } else {
            tasks.push((entry.clone(), dst));
        }
    }

    if !tasks.is_empty() {
        let cpu = std::thread::available_parallelism()
            .map(|n| n.get())
            .unwrap_or(2);
        let workers = (cpu / 2).clamp(1, 4);
        let results: Vec<(PathBuf, PathBuf, bool)> = std::thread::scope(|s| {
            let mut out: Vec<(PathBuf, PathBuf, bool)> = Vec::new();
            for chunk in tasks.chunks(workers) {
                let mut handles = Vec::new();
                for (src, dst) in chunk {
                    let src = src.clone();
                    let dst = dst.clone();
                    handles.push(s.spawn(move || {
                        let ok = make_thumb(&src, &dst);
                        (src, dst, ok)
                    }));
                }
                for h in handles {
                    if let Ok(r) = h.join() {
                        out.push(r);
                    }
                }
            }
            out
        });
        for (src, dst, ok) in results {
            if ok {
                mapping.insert(
                    src.display().to_string(),
                    format!("file://{}", dst.display()),
                );
            }
        }
    }

    let map_file = cache_dir.join("thumbs_map.json");
    match serde_json::to_string(&mapping) {
        Ok(json) => {
            let tmp = PathBuf::from(format!("{}.tmp.{}", map_file.display(), std::process::id()));
            if fs::write(&tmp, &json).is_ok() {
                let _ = fs::rename(&tmp, &map_file);
            }
            println!("{}", json);
        }
        Err(_) => println!("{{}}"),
    }
}

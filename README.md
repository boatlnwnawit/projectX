# iDroid Browser Kit 🍎📱🏝️

เปิด **iOS ของ Apple ในเบราว์เซอร์** พร้อม **Dynamic Island เปิดค่าเริ่มต้น** และ **viewer แบบ low-latency ที่ปรับตัวตามเครื่อง** — ชุดติดตั้งสำเร็จรูปจาก [tiann/iDroid](https://github.com/tiann/iDroid)

iDroid รัน iOS (และ iPadOS, macOS, watchOS, tvOS) แบบ **native บน CPU arm64** (ไม่ใช่ emulator — ไม่มีการแปลคำสั่ง เพราะแทน kernel XNU ของ Apple ด้วย `ikernel`) โหมด Docker จะเปิด **web viewer แบบ interactive** ที่ `http://127.0.0.1:8080` — จอสัมผัส เสียง อินเทอร์เน็ต และการติดตั้ง `.ipa` ใช้จากเบราว์เซอร์ได้ทั้งหมด

## โครงสร้าง repo

| ไฟล์ | หน้าที่ |
| --- | --- |
| `docker-compose.yml` | รัน iOS ใน Docker โดย mount แพตช์ของชุดทับอิมเมจต้นทาง (read-only) |
| `entrypoint.sh` | แพตช์ entrypoint: เปิด Dynamic Island + ส่งพารามิเตอร์ความลื่นให้ viewer |
| `web-panel.py` | แพตช์ viewer: ตัดเฟรมเก่าทิ้ง (low-latency) + ปรับคุณภาพ JPEG ตามเครื่อง |
| `install-mac.sh` / `install-linux.sh` | ติดตั้งอัตโนมัติ: ตรวจเครื่อง เลือก preset รัน แล้วเปิดเบราว์เซอร์ |
| `docs/dynamic-island-study.md` | รายงานศึกษาระบบ Dynamic Island ฉบับเต็ม (กลไกจากซอร์สโค้ด + ข้อกำหนด Apple) |
| `docs/island-flow.html` | ผังลำดับการเปิด Dynamic Island บน iDroid ตั้งแต่ธงจนถึงเบราว์เซอร์ |
| `LICENSE` | GPL-3.0-or-later (ตามโครงการต้นทาง) |

## มีอะไรใหม่ในชุดนี้ (เทียบกับ upstream ตรง)

| ของ | รายละเอียด |
| --- | --- |
| 🏝️ **Dynamic Island เปิดอยู่** | ส่ง `--dynamic-island always` ให้ ikernel (ธงจริงของ upstream, `kernel/main.cpp`) และรัน `fwprep job -island-fill yes` เพื่อให้ SpringBoard วาด idle pill — iOS จะแสดง Dynamic Island ของตัวเองแทนรอย notch ของ iPhone 14 เลือก `always` / `activities` / `off` ได้ |
| ⚡ **Viewer แบบ low-latency** | ปัญหาของ viewer ต้นฉบับ: ถ้าเครื่อง host encode JPEG ไม่ทัน 60fps เฟรมจะ**สะสมใน socket buffer ทำให้ lag โตขึ้นเรื่อย ๆ** ชุดนี้แก้ให้ "เฟรมใหม่ชนะ": ตัดเฟรมเก่าทิ้งอัตโนมัติ จึงลื่นแม้เครื่องอ่อน ทดสอบแล้วกับ mock panel: หน่วงไม่สะสม, อินพุต (แตะ/ปัด/ปุ่ม) ส่งถึงครบ 100% ไม่ desync |
| 🎚️ **ปรับความลื่นตามเครื่องได้** | `IDROID_WEB_QUALITY` (30–95) และ `IDROID_WEB_MAX_WIDTH` (px) — ยิ่งต่ำยิ่งลื่น พร้อม preset ในสคริปต์ติดตั้ง |
| 🔍 **auto-detect** | ถ้าอิมเมจยังเก่า (ธง Dynamic Island ไปอยู่ใน `latest` ตั้งแต่ 26 ธ.ค. 2026; release v0.9 ยังไม่มี) entrypoint จะข้าม island ให้และบูตตามปกติ — ไม่พังกับอิมเมจเก่า |

ไฟล์ที่แก้จาก upstream: `entrypoint.sh` และ `web-panel.py` (mount ทับตัวในอิมเมจแบบ read-only — ไม่ต้อง build เอง) ส่วน `docker-compose.yml` เริ่มจากต้นฉบับแล้วเพิ่มตัวแปรชุดนี้ ทั้งหมด GPL-3.0-or-later ตามต้นทาง

## ต้องมีอะไรบ้าง (สำคัญ!)

| อย่าง | รายละเอียด |
| --- | --- |
| **CPU** | **arm64 จริงเท่านั้น** — Apple Silicon (M1–M4) หรือ Linux arm64 เช่น Raspberry Pi 5 / Ampere / Grace |
| **Kernel** (Linux) | 5.13+ (5.10/4.19 ได้เฉพาะเงื่อนไขพิเศษ) |
| **RAM** | ≥ 8 GB ที่ Docker ใช้ได้ |
| **ดิสก์ว่าง** | ~40 GB (firmware iOS ~11 GB โหลดจากเซิร์ฟเวอร์ Apple ในการบูตครั้งแรก) |
| **Docker** | Docker Desktop / OrbStack / Colima (Mac), Docker Engine (Linux) |
| **อิมเมจ** | `ghcr.io/tiann/idroid:latest` — Dynamic Island อยู่ใน `latest` (สร้างจาก main ทุก push) แต่ยังไม่อยู่ใน release v0.9 |

> ⚠️ ถ้าเครื่องเป็น Intel x86_64 จะรันไม่ได้ — iDroid ไม่มีโหมดจำลอง CPU ต้องเป็น arm64 เท่านั้น

## วิธีติดตั้ง (3 ขั้น)

```sh
git clone https://github.com/boatlnwnawit/projectX.git idroid-browser-kit
cd idroid-browser-kit
chmod +x install-mac.sh install-linux.sh

# Mac Apple Silicon:
./install-mac.sh

# Linux arm64:
./install-linux.sh
```

สคริปต์จะตรวจ CPU / kernel / RAM / ดิสก์ให้ ถาม preset ความลื่น (crisp / smooth / fastest) และโหมด Dynamic Island แล้วดึงอิมเมจ รัน container และเปิดเบราว์เซอร์ที่ `http://127.0.0.1:8080` ให้อัตโนมัติ

**การบูตครั้งแรกจะช้า:** ตัว container จะดาวน์โหลด firmware iOS (~11 GB) จากเซิร์ฟเวอร์ของ Apple และเตรียม rootfs ดูความคืบหน้าได้ด้วย `docker compose logs -f idroid` การรันครั้งต่อไปจะใช้ volume `idroid-data` ที่เก็บไว้แล้ว จึงบูตเร็วกว่ามาก

เมื่อบูตเสร็จ หน้าโฮมของ iOS จะแสดง **Dynamic Island** แทนรอย notch และ Live Activities จะแสดงบน island ตามปกติของ iOS

## ใช้เบราว์เซอร์อย่างไร

เมื่อเข้า `http://127.0.0.1:8080` แล้วจะเห็น iPhone จำลองบนหน้า ลอง:

- **แตะ/ปัด** บนจอเหมือนใช้ iPhone จริง
- **ปัดขึ้นจากแถบ home bar** เพื่อกลับหน้า home
- ติดตั้งแอป `.ipa` ผ่านปุ่ม upload ใน web viewer
- เสียงและอินเทอร์เน็ตทำงานผ่าน container
- ดูสถานะ viewer ได้ที่ `/api/status` (จะมี `dropped` = จำนวนเฟรมเก่าที่ถูกตัดเพื่อรักษาความลื่น)

## ปรับความลื่น (ลด lag) ให้เครื่อง

ความลื่นขึ้นกับ 2 อย่าง: ความเร็ว CPU ของ host (encode JPEG) และความกว้างสตรีม ปรับได้ตามเครื่อง:

```sh
# เครื่องแรง (เช่น M3/M4): ภาพชัด
IDROID_WEB_QUALITY=82 IDROID_WEB_MAX_WIDTH=720 docker compose up -d

# ปกติ (default ของชุด): สมดุล
IDROID_WEB_QUALITY=70 IDROID_WEB_MAX_WIDTH=640 docker compose up -d

# เครื่องอ่อน / ดูผ่าน Wi-Fi ระยะไกล: ลื่นสุด
IDROID_WEB_QUALITY=55 IDROID_WEB_MAX_WIDTH=480 docker compose up -d
```

ยังมีธง ikernel เสริมผ่าน `IDROID_ARGS` สำหรับจอจริง (ใน Docker ไม่มีจอ จึงมีผลจำกัดแต่ใส่ได้):

- `IDROID_REFRESH=30|60|120` — อัตราส่งเฟรมสูงสุด (Hz) ของ panel
- `--no-frame-pace` — แสดงเฟรมทันทีที่มี ไม่รอจังหวะ refresh (ลด input lag บนจอที่รองรับ)

## คำสั่งจัดการ

| ทำอะไร | คำสั่ง |
| --- | --- |
| ดู log ระหว่างบูต | `docker compose logs -f idroid` |
| หยุด | `docker compose down` |
| เริ่มใหม่ | `docker compose up -d` |
| ล้างข้อมูล iOS ทั้งหมด (รวม firmware) | `docker compose down -v` |
| ปิด/เปลี่ยน Dynamic Island | `IDROID_ISLAND=off docker compose up -d` (หรือ `activities`) |

## เปิดให้เครื่องอื่นในเน็ตเวิร์กเข้าถึง

โดยดีฟอลต์ viewer ถูก bind ไว้ที่ `127.0.0.1` ถ้าอยากให้เครื่องอื่น (เช่น iPad ในบ้าน) เข้าได้ ให้รันแบบนี้:

```sh
IDROID_BIND_HOST=0.0.0.0 docker compose up -d
```

แล้วเปิด `http://<IP ของเครื่อง host>:8080` — ทำเฉพาะในเน็ตเวิร์กที่คุณเชื่อถือได้เท่านั้น

## เอกสารศึกษา (docs/)

- [docs/dynamic-island-study.md](docs/dynamic-island-study.md) — รายงานศึกษาระบบ Dynamic Island ฉบับสมบูรณ์: กลไกจริงในซอร์สโค้ด iDroid (`--dynamic-island`, device tree, `fwprep -island-fill`), ตารางขนาด/อนิเมชันตามข้อกำหนด Apple และแนวทางลื่นทุกระดับเครื่อง
- [docs/island-flow.html](docs/island-flow.html) — ผังลำดับ 4 เฟส จากธงใน entrypoint จนถึงเฟรมในเบราว์เซอร์ (เปิดในเบราว์เซอร์ได้)

## แก้ปัญหาที่พบบ่อย

- **เบราว์เซอร์ขาวเปล่า / รอนาน** — การบูตครั้งแรกต้องโหลด firmware ~11 GB ให้เช็ค `docker compose logs -f idroid` ให้เสร็จก่อน แล้วเปิดเบราว์เซอร์เข้าใหม่
- **ไม่เห็น Dynamic Island** — เช็คใน log ว่ามีบรรทัด `[idroid] Dynamic Island: always`; ถ้าไม่มีแสดงว่าอิมเมจเก่า ให้ `docker compose pull` แล้วรันใหม่ (island อยู่ใน `latest` ตั้งแต่ 26 ธ.ค. 2026) และต้องรันด้วย entrypoint ของชุดนี้ (ใน compose แล้ว)
- **ยังรู้สึก lag บนเครื่องอ่อน** — ลด `IDROID_WEB_MAX_WIDTH` ลง (เช่น 480) และ/หรือ `IDROID_WEB_QUALITY` (เช่น 55) แล้ว `docker compose up -d` ใหม่
- **Kernel เก่ากว่า 5.13 (Linux)** — ดู [KNOWN-ISSUES.md](https://github.com/tiann/iDroid/blob/main/KNOWN-ISSUES.md) ของ upstream
- **RAM น้อยกว่า 8 GB** — อาจบูตไม่สำเร็จ ลองเพิ่ม RAM ให้ Docker VM
- **อยากลองแบบไม่ต้องติดตั้ง** — เว็บ [idroid.run](https://idroid.run) มี phone mockup แบบ interactive ให้เล่น (เป็น simulation ไม่ใช่ iOS จริง)

## อ้างอิง

- โปรเจกต์ต้นทาง: https://github.com/tiann/iDroid
- อิมเมจ Docker: `ghcr.io/tiann/idroid:latest`
- Dynamic Island ใน upstream: ธง `--dynamic-island activities|always` (docs/development.md) — ชุดนี้แค่เปิดให้อัตโนมัติ

## ลิขสิทธิ์

iDroid เป็นโปรเจกต์อิสระ (GPL-3.0-or-later) ไม่ได้รับการรับรองจาก Apple หรือ Google การแก้ไขในชุดนี้ (entrypoint.sh, web-panel.py, docker-compose.yml, สคริปต์ติดตั้ง) อยู่ภายใต้สัญญาเดียวกัน — ดู [LICENSE](LICENSE) iOS, iPhone, iPad, macOS, watchOS, tvOS เป็นเครื่องหมายการค้าของ Apple Inc.; Android เป็นเครื่องหมายการค้าของ Google LLC

# Một vòng mã PRESENT-80 trên FPGA

Đồ án Thực tập cơ sở 2 hiện thực một vòng PRESENT-80 trên bo Arty A7-35T. Lõi nhận trạng thái và khóa vòng, mỗi giá trị dài 64 bit, rồi thực hiện `addRoundKey`, `sBoxLayer` và `pLayer`. MicroBlaze dùng AXI4-Lite để nạp dữ liệu, phát lệnh `START`, chờ `DONE` và đọc kết quả. Đầu ra là trạng thái sau một vòng.

## Cấu trúc repo

| Đường dẫn | Nội dung |
|---|---|
| `PRESENT/PRESENT.xpr` | Project Vivado 2022.2 |
| `PRESENT/present_round_80.v` | Lõi tổ hợp một vòng PRESENT |
| `PRESENT/rtl_axi/` | RTL của giao diện AXI4-Lite |
| `PRESENT/tb_present_round_80.sv` | Testbench của lõi một vòng |
| `PRESENT/tb_present_axi.sv` | Testbench đọc, ghi thanh ghi và kiểm tra `START/DONE` qua AXI |
| `ip_repo/present_rnd_ip_1_0/` | Gói IP tùy chỉnh dùng trong Block Design |
| `PRESENT/vitis_workspace/present_80/src/` | Mã C kiểm thử trên MicroBlaze |

## Build bằng Vivado 2022.2

1. Clone repo và mở `PRESENT/PRESENT.xpr`.
2. Trong **Settings → IP → Repository**, kiểm tra Vivado đã nhận gói `ip_repo/present_rnd_ip_1_0`. Nếu cần, thêm đường dẫn tới gói IP trong bản clone.
3. Mở Block Design `design_1`, chạy **Validate Design** và **Generate Output Products**. Nếu thiếu `design_1_wrapper`, chọn **Create HDL Wrapper**.
4. Chạy **Generate Bitstream**, rồi chọn **File → Export → Export Hardware → Include bitstream** để tạo `design_1_wrapper.xsa`.

## Chạy kiểm thử bằng Vitis 2022.2

1. Mở một workspace mới và tạo **Application Project** từ file `.xsa` đã xuất. Chọn `microblaze_0`, hệ điều hành `standalone` và mẫu **Empty Application**.
2. Đưa mã từ `PRESENT/vitis_workspace/present_80/src/` vào thư mục `src/` của ứng dụng.
3. Build ứng dụng, nạp bitstream và chạy chương trình trên bo. Mở Serial Terminal ở **115200 baud** để xem kết quả đối chiếu giữa phần cứng, hàm C tham chiếu và giá trị kỳ vọng.

Trong lần kiểm thử được ghi trong báo cáo, cả 5 ca trên bo đều `PASS` và chương trình in `Failures: 0`.

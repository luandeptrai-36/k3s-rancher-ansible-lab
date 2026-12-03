# Lab: K3s + Rancher + Ansible — Kubernetes "trọn bộ" trên WSL2

Dựng một cluster **Kubernetes hoàn chỉnh** (phân phối K3s của SUSE/Rancher) kèm **Rancher UI** quản trị trên một máy laptop Windows, toàn bộ được provision tự động bằng **Ansible** — không cần VMware/VirtualBox, không cần cloud.

> Viết cho người mới bắt đầu theo đúng tinh thần "học thêm": mỗi playbook một vai trò, có thể đọc lần lượt từ trên xuống.

## Kiến trúc

```
┌───────────────────── Windows (WSL2, systemd) ─────────────────────┐
│                                                                   │
│   ~/.kube/config ──┐                                              │
│   (user admin123)   │                                              │
│                     ▼                                              │
│               ┌─────────────── K3s (single node) ─────────────┐   │
│               │  control-plane + etcd + containerd + kubelet  │   │
│               │  API server :6443 ── traefik ingress :80/:443 │   │
│               └──────────┬───────────────────────────────────┘   │
│                          │ pods                                   │
│              ┌───────────┴────────────────┐                       │
│              │ cattle-system/rancher × 3   │  ← Rancher UI       │
│              │ kube-system/traefik, coredns │                     │
│              │ (system-agent các thứ)       │                     │
│              └─────────────────────────────┘                       │
│                                                                   │
└───────────────────────────────────────────────────────────────────┘
        Browser Windows:  https://localhost  ← Rancher UI (self-signed)

Ansible (cũng chạy trong WSL) provision toàn bộ bằng 1 lệnh
```

## Cách chạy

Yêu cầu duy nhất: **WSL2 có systemd** (Windows 11 hoặc Windows 10 22H2, `/etc/wsl.conf` có `[boot] systemd=true`).

```bash
# 1) Vào thư mục repo (ví dụ sau khi clone về F:\ hoặc ~)
cd k3s-rancher-lab

# 2) Chạy toàn bộ (~5-10 phút lần đầu, kéo images)
ansible-playbook site.yml --ask-become-pass
# hoặc trong WSL không thiết password sudo:
#   wsl.exe -u root -e ansible-playbook site.yml

# 3) Vào Rancher UI
#    https://localhost   → username: admin / bootstrap password: lab-bootstrap-123
#    Browser Windows không vào được? Chạy portproxy.bat (chuột phải -> Run as administrator)
```

Kiểm chứng nhanh cluster sống:

```bash
k3s kubectl get nodes -o wide                      # node Ready
k3s kubectl get pods -A                            # rancher, traefik, coredns... Running
k3s kubectl apply -f manifests/demo-nginx.yml      # app demo
curl http://localhost:30080                        # nginx trả lời
```

Dọn dẹp sạch sẽ:

```bash
/usr/local/bin/k3s-killall.sh && /usr/local/bin/k3s-uninstall.sh
```

## Những gì học được từ repo này

| Phần | Kiến thức |
|---|---|
| `site.yml` + `roles/` | Ansible role pattern: 1 vai trò/repo section, idempotent (chạy lại không hỏng) |
| `roles/k3s` | Cài K3s, service systemd, chờ node Ready bằng lệnh `kubectl wait` |
| `roles/rancher` | Khai báo **HelmChart CRD** — K3s tự cài chart, không cần helm CLI; quản lý **dependency giữa các chart** (cert-manager → Rancher) |
| `roles/rancher/templates/*.j2` | Variable Ansible + Helm values chồng nhau |
| `inventory/hosts.yml` | Inventory "connection local" — điểm khởi đầu để mở rộng thành 4 VM (xem docs/) |
| `manifests/demo-nginx.yml` | Deployment + Service + NodePort — sao chép thế này cho app thật sau này |

Bài học vận hành rút ra trên chính hệ production của mình: **deploy bằng tay (scp + php -l) mỗi lần thêm 1% rủi ro; declarative kubectl apply + Ansible giảm còn ~0%** vì cùng một file YAML cho 1 máy hay 100 máy.

## Nhật ký troubleshooting (lỗi thật gặp khi dựng lab)

| # | Triệu chứng | Nguyên nhân | Cách sửa |
|---|---|---|---|
| 1 | `strict decoding error: unknown field "spec.bootstrapPassword"` | Đặt nhầm `bootstrapPassword` ở `spec` của HelmChart CRD — nó là **chart value** của Rancher | Chuyển vào `spec.values.bootstrapPassword` |
| 2 | `no matches for kind "Issuer" in version "cert-manager.io/v1"` | Rancher chart phụ thuộc CRD của **cert-manager**, phải cài cert-manager trước | Thêm HelmChart cert-manager, `wait` Available rồi mới cài Rancher |
| 3 | `Error from server (NotFound): deployments.apps "rancher" not found` khi `kubectl wait` | `kubectl wait deployment` fail ngay nếu object chưa tồn tại — job helm-install cần vài chục giây tải chart | Thêm vòng lặp `until` poll `get deployment` trước khi `wait` |
| 4 | Pods cert-manager chạy tốt nhưng `no matches for kind "Issuer"` vẫn còn | Controller **HelmChart của K3s không cài thư mục `crds/` của chart** (khác `helm install` thật) | Tải + `kubectl apply` file `cert-manager.crds.yaml` của đúng version đang chạy |
| 5 | Browser Windows vào `https://localhost` không được (trong WSL vẫn 200) | **localhost forwarding Windows→WSL chết** — lỗi đã biết của WSL2 NAT mode, không có process nào LISTEN bên Windows | Chạy `portproxy.bat` **là admin** (netsh bridge 127.0.0.1:443/6443/30080 → IP WSL; chạy lại sau mỗi lần WSL restart vì IP đổi) |


## Mở rộng (kế hoạch)

- [ ] 4 VM: 1 Rancher + 3 node K3s (server + 2 agent) trên VirtualBox — đủ RAM 16GB, disk ~40GB (xem `docs/TOPOLOGY_4VM.md`)
- [ ] Thêm node agent thứ 2 vào cluster WSL (2 distro WSL)
- [ ] Giữ app PHP của dự án MBF DS chạy thử trong pod (deployment + configmap + secret)

## Ghi chú / FAQ

- **WSL hết RAM?** Rancher gồm 3 pod nếu líder đủ; bản single-node tốn ~2-3GB RAM ổn định sau khi upload caches.
- **Browser cảnh báo certificate** — Rancher tự sinh self-signed CA cho `localhost`; chọn "Accept" là vào được.
- **Chưa cài traefik 80/443 bị ai chiếm?** Trong: chuyển `values.ingress.tls.source: secret`, đổi hostname, hoặc chạy service `type: NodePort` port 30000+.
- **Chạy repo từ /mnt (ổ Windows mount trong WSL)?** Ansible bỏ qua `ansible.cfg` vì thư mục world-writable — thêm `-i inventory/hosts.yml` vào lệnh chạy.
- **Tắt/mở lại máy:** service `k3s` systemd tự bật theo WSL; không cần chạy lại playbook.

*Tên repo gợi ý khi push: `k3s-rancher-ansible-lab`*

# Kế hoạch mở rộng: 4 VM (Rancher tách riêng khỏi cluster)

Topology tiếp theo khi muốn thực hành **multi-node thật** (nhân bản từ chính inventory của repo này — chỉ đổi `ansible_connection` sang SSH):

```
                        VirtualBox host-only: 192.168.56.0/24
                        ┌──────────┬──────────┬──────────┐
                        │          │          │          │
        ┌───────────▼───┐ ┌────────▼─────┐ ┌──▼────────┐ ┌▼───────────┐
        │  vm-rancher   │ │ vm-k3s-srv  │ │ vm-k3s-w01│ │ vm-k3s-w02 │
        │  .56.10       │ │ .56.11      │ │ .56.12    │ │ .56.13     │
        │  Docker       │ │ K3s server  │ │ K3s agent │ │ K3s agent  │
        │  port 80/443  │ │ 6443        │ │           │ │            │
        └───────────────┘ └─────────────┘ └───────────┘ └────────────┘
        Ansible (WSL) quản toàn bộ qua SSH key
```

## Vì sao tách Rancher khỏi cluster

Nếu Rancher chạy **trong chính cluster nó quản lý**: cluster hỏng -> mất luôn UI quản trị -> khó sửa. Lab thì ghép vào cluster cho nhẹ (như repo này đang làm: single-node), production thì tách.

## Thông số đề xuất (máy 16GB RAM / ổ F: trống 103GB)

| Máy | IP | vCPU | RAM | Disk | Vai trò |
|---|---|---|---|---|---|
| vm-rancher | 192.168.56.10 | 2 | 3 GB | 20 GB | Docker + Rancher |
| vm-k3s-srv | 192.168.56.11 | 2 | 2 GB | 20 GB | K3s server (etcd sqlite) |
| vm-k3s-w01 | 192.168.56.12 | 1 | 1.5 GB | 20 GB | K3s agent |
| vm-k3s-w02 | 192.168.56.13 | 1 | 1.5 GB | 20 GB | K3s agent |

Tổng ~8 GB RAM (Windows giữ ~6 GB), đĩa thin-provisioned thực dùng ~10-15 GB/VM.

## Inventory mở rộng (việc cần làm khi triển khai)

```yaml
all:
  children:
    rancher:
      hosts: { vm-rancher: { ansible_host: 192.168.56.10 } }
    k3s_server:
      hosts: { vm-k3s-srv: { ansible_host: 192.168.56.11 } }
    k3s_agents:
      hosts:
        vm-k3s-w01: { ansible_host: 192.168.56.12 }
        vm-k3s-w02: { ansible_host: 192.168.56.13 }
  vars:
    ansible_user: lab
    ansible_ssh_private_key_file: ~/.ssh/lab_key
```

Roles hiện tại giữ nguyên, thêm: role k3s tách `server.yml`/`agent.yml` (agent cần `K3S_URL` + `K3S_TOKEN` lấy từ `/var/lib/rancher/k3s/server/node-token` của server, phân phát bằng `hostvars`).

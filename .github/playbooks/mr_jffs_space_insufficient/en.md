Diagnostics show `/jffs` has only `{{free_mib}} MiB` free (platform: `{{platform}}`), below the **`15 MiB`** minimum required for atomic installation and rollback snapshots.

Steps to free space:
1. SSH into the router and inspect large directories via `df -h /jffs && du -sh /jffs/* /koolshare/* 2>/dev/null | sort -hr | head -n 15`.
2. Remove unused legacy plugin tarballs or oversized logs until `/jffs` has at least `15 MiB` free, then retry.

Documentation: https://merlinv2ray.com/en/

***
*Automated reply, reviewed by maintainers*

#include "LibArchiveBridge.h"
#include <archive.h>
#include <archive_entry.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

static int make_dirs_for_path(const char *full_path, bool is_dir) {
    char tmp[4096];
    size_t len = strlen(full_path);
    if (len == 0 || len >= sizeof(tmp)) return -1;
    memcpy(tmp, full_path, len + 1);

    char *p = tmp + 1;
    while (*p) {
        if (*p == '/') {
            *p = '\0';
            mkdir(tmp, 0755);
            *p = '/';
        }
        p++;
    }
    if (is_dir) {
        mkdir(tmp, 0755);
    }
    return 0;
}

static bool is_safe_relative_path(const char *rel) {
    if (!rel || rel[0] == '\0' || rel[0] == '/') return false;
    if (strstr(rel, "..") != NULL) {
        // Reject parent directory traversal segments
        const char *p = rel;
        while ((p = strstr(p, "..")) != NULL) {
            bool left_ok = (p == rel || *(p - 1) == '/');
            bool right_ok = (*(p + 2) == '\0' || *(p + 2) == '/');
            if (left_ok && right_ok) return false;
            p += 2;
        }
    }
    return true;
}

int gal_extract_archive(
    const char *archive_path,
    const char *dest_dir,
    const char *passphrase,
    gal_extract_progress_cb progress_cb,
    void *ctx,
    char *error_buf,
    int error_buf_len
) {
    struct archive *a = archive_read_new();
    if (!a) {
        snprintf(error_buf, error_buf_len, "Failed to allocate archive reader");
        return -1;
    }

    archive_read_support_filter_all(a);
    archive_read_support_format_all(a);
    if (passphrase && passphrase[0] != '\0') {
        archive_read_add_passphrase(a, passphrase);
    }

    // 64KB read buffer for disk-to-disk streaming
    int r = archive_read_open_filename(a, archive_path, 65536);
    if (r != ARCHIVE_OK) {
        snprintf(error_buf, error_buf_len, "%s", archive_error_string(a) ?: "Cannot open archive");
        archive_read_free(a);
        return -1;
    }

    struct archive_entry *entry = NULL;
    int files_extracted = 0;
    int64_t total_bytes = 0;
    int result = 0;

    while ((r = archive_read_next_header(a, &entry)) == ARCHIVE_OK) {
        const char *rel_path = archive_entry_pathname(entry);
        if (!is_safe_relative_path(rel_path)) {
            archive_read_data_skip(a);
            continue;
        }

        char out_path[4096];
        snprintf(out_path, sizeof(out_path), "%s/%s", dest_dir, rel_path);

        mode_t filetype = archive_entry_filetype(entry);
        if (filetype == AE_IFDIR) {
            make_dirs_for_path(out_path, true);
            continue;
        }

        if (filetype != AE_IFREG) {
            archive_read_data_skip(a);
            continue;
        }

        make_dirs_for_path(out_path, false);

        FILE *out = fopen(out_path, "wb");
        if (!out) {
            snprintf(error_buf, error_buf_len, "Cannot write %s (errno=%d)", rel_path, errno);
            result = -1;
            break;
        }

        const void *buff = NULL;
        size_t size = 0;
        la_int64_t offset = 0;
        int data_r = ARCHIVE_OK;

        while ((data_r = archive_read_data_block(a, &buff, &size, &offset)) == ARCHIVE_OK) {
            if (size > 0 && fwrite(buff, 1, size, out) != size) {
                snprintf(error_buf, error_buf_len, "Disk write failed for %s", rel_path);
                result = -1;
                break;
            }
            total_bytes += (int64_t)size;
        }
        fclose(out);

        if (result != 0) break;

        if (data_r != ARCHIVE_EOF) {
            const char *err_str = archive_error_string(a);
            if (err_str && (strstr(err_str, "Passphrase") || strstr(err_str, "password") || strstr(err_str, "encrypted"))) {
                snprintf(error_buf, error_buf_len, "%s", err_str);
                result = -2;
            } else {
                snprintf(error_buf, error_buf_len, "%s", err_str ?: "Archive decompression failed");
                result = -1;
            }
            break;
        }

        files_extracted++;
        if (progress_cb) {
            progress_cb(files_extracted, total_bytes, rel_path, ctx);
        }
    }

    if (result == 0 && r != ARCHIVE_EOF) {
        const char *err_str = archive_error_string(a);
        if (err_str && (strstr(err_str, "Passphrase") || strstr(err_str, "password") || strstr(err_str, "encrypted"))) {
            snprintf(error_buf, error_buf_len, "%s", err_str);
            result = -2;
        } else {
            snprintf(error_buf, error_buf_len, "%s", err_str ?: "Header read error");
            result = -1;
        }
    }

    archive_read_close(a);
    archive_read_free(a);
    return result;
}

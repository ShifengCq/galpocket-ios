#ifndef LIBARCHIVE_BRIDGE_H
#define LIBARCHIVE_BRIDGE_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef void (*gal_extract_progress_cb)(int files_extracted, int64_t bytes_written, const char *current_path, void *ctx);

/// Stream-extracts .7z / .rar / .zip / .tar / .apk / .ipa directly from disk to disk
/// using 64KB chunks so 10GB+ archives use minimal RAM.
/// Returns 0 on success, -1 on general error, -2 if password required/incorrect.
int gal_extract_archive(
    const char *archive_path,
    const char *dest_dir,
    const char *passphrase,
    gal_extract_progress_cb progress_cb,
    void *ctx,
    char *error_buf,
    int error_buf_len
);

#ifdef __cplusplus
}
#endif

#endif

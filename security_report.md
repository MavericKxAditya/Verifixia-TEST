# Verifixia Backend Security Report

This document outlines the complete security mechanisms implemented in the Verifixia backend, focusing on protections against the OWASP Top 10 vulnerabilities and general best practices.

## 1. Web Application Firewall (WAF) Middleware
The application utilizes a custom `WAF` middleware (implemented in `waf.py`) that executes before and after every incoming request.

### Core Functions:
- **Rate Limiting**: Protects against Brute Force and Denial-of-Service (DoS) attacks.
  - **Limit**: 150 requests per 60 seconds per IP.
  - **Action**: Returns `429 Too Many Requests` if exceeded.
- **Payload Inspection**: Recursively scans URL parameters, Form data, and JSON bodies for malicious payloads.
  - **SQL Injection (SQLi)**: Blocks common SQL commands (e.g., `UNION SELECT`, `DROP TABLE`, `1=1`).
  - **Cross-Site Scripting (XSS)**: Blocks script tags and common JavaScript event handlers (e.g., `<script>`, `onload=`).
  - **Path Traversal / Local File Inclusion (LFI)**: Blocks attempts to access unauthorized directories (e.g., `../`, `/etc/passwd`, `windows\system32`).
  - **Command Injection**: Blocks shell commands and chaining operators (e.g., `&&`, `|`, `wget`, `bash`).
- **Action**: Returns `403 Forbidden` and logs the IP and blocked pattern.

## 2. File Upload Validation
File uploads (via the `/api/upload` endpoint) are rigorously checked to prevent malicious file execution.

### Core Functions:
- **Extension Validation**: Verifies that the file extension matches a strictly defined whitelist of allowed image and video formats (`png`, `jpg`, `jpeg`, `gif`, `webp`, `mp4`, `mov`, `avi`, `mkv`, `webm`).
- **Magic Bytes (File Signature) Validation**: Reads the first 12 bytes of the uploaded file to ensure its internal signature matches the expected format (e.g., JPEG's `\xff\xd8\xff`, PNG's `\x89\x50\x4e\x47`). This prevents attackers from renaming executable files (like a `.php` or `.exe` shell) to an allowed extension like `.jpg` to bypass extension checks.
- **Action**: Returns `403 Forbidden` if the content signature does not match the allowed formats.

## 3. Secure HTTP Headers
The WAF injects critical security headers into every outgoing response to mitigate Security Misconfigurations (A05:2021).

### Headers Implemented:
- `X-Content-Type-Options: nosniff`: Prevents MIME-sniffing, forcing the browser to stick with the declared content-type.
- `X-Frame-Options: DENY`: Prevents the site from being rendered in an iframe, protecting against Clickjacking.
- `X-XSS-Protection: 1; mode=block`: Enables the browser's built-in XSS filter.
- `Strict-Transport-Security: max-age=31536000; includeSubDomains`: Enforces HTTPS for all connections for 1 year.
- `Referrer-Policy: strict-origin-when-cross-origin`: Controls how much referrer information is included with requests.
- `Content-Security-Policy (CSP)`: Restricts where resources (scripts, images, styles) can be loaded from. Currently configured to allow self-origin and localhost for development environments.

## 4. Input Sanitization & Data Safety
- **Filename Sanitization**: Uses `werkzeug.utils.secure_filename` to sanitize uploaded filenames, removing dangerous characters that could lead to path traversal when saving files.
- **UUID Generation**: All uploaded files are renamed with a unique UUID prefix (e.g., `uuid_filename.ext`) to prevent file overwriting and make predictability difficult.
- **Log Field Truncation**: Inputs like `session_id` are explicitly truncated to a maximum length (e.g., 64 characters) to mitigate potential memory or storage exhaustion (DoS) attacks.

## 5. Cross-Origin Resource Sharing (CORS)
- CORS is strictly configured to only allow requests from explicit, trusted origins (configurable via the `CORS_ORIGINS` environment variable) and allowed local development ports.
- It explicitly allows necessary headers and methods while rejecting unauthorized domains.

## Summary of OWASP Mitigations
| OWASP Vulnerability | Mitigation Implemented |
|---------------------|------------------------|
| **A01: Broken Access Control** | WAF Path Traversal patterns, CORS strict origins. |
| **A03: Injection** | WAF SQLi, XSS, and Command Injection regex patterns. |
| **A04: Insecure Design** | File Signature validation preventing malicious file execution. |
| **A05: Security Misconfiguration**| Secure HTTP Headers (HSTS, X-Frame-Options, CSP, etc.). |
| **A08: Software & Data Integrity**| secure_filename and UUIDs for file storage integrity. |

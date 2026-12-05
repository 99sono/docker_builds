# DGX Spark certificates

Place the self-signed/public certificates for the DGX Spark servers (`spark01` and
`spark02`) in this folder before building the image. They are used during the image
build (`COPY` + `update-ca-certificates`) so that TLS to `https://spark01` and
`https://spark02` works inside the container at runtime.

The files are typically copied from the host's `/usr/local/share/ca-certificates/`,
e.g.:

```bash
sudo cp /usr/local/share/ca-certificates/spark01-nginx-selfsigned.crt .
sudo cp /usr/local/share/ca-certificates/spark02-nginx-selfsigned.crt .
```

The `.crt` files are git-ignored (see `.gitignore` in this folder) and must never be
committed or published. Only `.gitkeep`, `.gitignore` and this `README.md` are tracked.

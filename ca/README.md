Root certificates of the organisation's own certificate authority, PEM, go
here on a server (LZ-99). The API trusts every .pem, .crt and .cer file in this
folder as well as the public authorities. See README.md, "Your certificate authority".

Never commit one: this folder is for this server only.

FROM php:8.2-fpm-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq-dev libzip-dev libpng-dev libjpeg-dev libfreetype6-dev libicu-dev \
    libonig-dev libxml2-dev libbz2-dev postgresql-client p7zip-full unzip curl \
 && docker-php-ext-configure gd --with-freetype --with-jpeg \
 && docker-php-ext-install pdo_pgsql pgsql zip gd intl mbstring xml curl bz2 exif gettext opcache \
 && rm -rf /var/lib/apt/lists/*
# ionCube Loader Linux resmi (gratis) dari ioncube.com
RUN curl -fsSL https://downloads.ioncube.com/loader_downloads/ioncube_loaders_lin_x86-64.tar.gz -o /tmp/ioncube.tar.gz \
 && tar -xzf /tmp/ioncube.tar.gz -C /tmp \
 && cp /tmp/ioncube/ioncube_loader_lin_8.2.so "$(php -r 'echo ini_get("extension_dir");')/" \
 && echo "zend_extension=ioncube_loader_lin_8.2.so" > /usr/local/etc/php/conf.d/00-ioncube.ini \
 && rm -rf /tmp/ioncube*
RUN { \
  echo "upload_max_filesize=512M"; \
  echo "post_max_size=512M"; \
  echo "memory_limit=-1"; \
  echo "max_execution_time=0"; \
  echo "output_buffering=4096"; \
  echo "session.save_path=/var/www/erapor/writable/session"; \
} > /usr/local/etc/php/conf.d/erapor.ini
# php-fpm dengarkan 9001 (9000 sering dipakai layanan lain)
RUN sed -i 's#listen = 127.0.0.1:9000#listen = 127.0.0.1:9001#' /usr/local/etc/php-fpm.d/www.conf || true
WORKDIR /var/www/erapor

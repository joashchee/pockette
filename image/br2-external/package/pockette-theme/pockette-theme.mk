################################################################################
# r3i6nos's LOVE theme, copied into this package by tools/sync-r3i6nos-theme.sh (never edited here). LOVE apps made for r3i6nos read
# R3I6NOS_THEME, else /opt/loveos/theme: pockette-run-game sets the first, and the link covers an app that names the path itself.
################################################################################

POCKETTE_THEME_VERSION = r3i6nos
POCKETTE_THEME_SITE = $(BR2_EXTERNAL_POCKETTE_PATH)/package/pockette-theme/theme
POCKETTE_THEME_SITE_METHOD = local
POCKETTE_THEME_LICENSE = MIT
POCKETTE_THEME_LICENSE_FILES = font/ansiapps-mono/LICENSE-MIT

define POCKETTE_THEME_INSTALL_TARGET_CMDS
	rm -rf $(TARGET_DIR)/usr/share/pockette/theme
	mkdir -p $(TARGET_DIR)/usr/share/pockette/theme/font/ansiapps-mono $(TARGET_DIR)/opt/loveos
	$(INSTALL) -m 0644 $(@D)/*.lua $(@D)/SOURCE.txt $(TARGET_DIR)/usr/share/pockette/theme/
	$(INSTALL) -m 0644 $(@D)/font/ansiapps-mono/* $(TARGET_DIR)/usr/share/pockette/theme/font/ansiapps-mono/
	$(INSTALL) -m 0644 $(BR2_EXTERNAL_POCKETTE_PATH)/package/pockette-theme/pockette/*.lua $(TARGET_DIR)/usr/share/pockette/theme/
	ln -sfn /usr/share/pockette/theme $(TARGET_DIR)/opt/loveos/theme
endef

$(eval $(generic-package))

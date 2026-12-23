{
  pkgs,
  lib,
  config,
  ...
}:
let
  # Every pref here is written as lockPref() into librewolf.overrides.cfg,
  # which LibreWolf evaluates at startup. Locked prefs can't be changed
  # from the UI/about:config and are never persisted to prefs.js, so Nix
  # stays the single source of truth: drop a key here and it falls back
  # to the LibreWolf default on next start.
  lockedPrefs = {
    "full-screen-api.transition-duration.enter" = "200 200";
    "full-screen-api.transition-duration.leave" = "200 200";
    "full-screen-api.transition.timeout" = 1000;
    "accessibility.force_disabled" = 1;
    "app.normandy.api_url" = "";
    "app.normandy.enabled" = false;
    "app.shield.optoutstudies.enabled" = false;
    "beacon.enabled" = false;
    "breakpad.reportURL" = "";
    "browser.aboutConfig.showWarning" = false;
    "browser.aboutwelcome.enabled" = false;
    "browser.bookmarks.showmobilebookmarks" = false;
    "browser.cache.disk.enable" = true;
    "browser.compactmode.show" = true;
    # Vertical tab layout (tabs in the sidebar). Needs the new sidebar.
    "sidebar.revamp" = true;
    "sidebar.verticalTabs" = true;
    "sidebar.verticalTabs.dragToPinPromo.dismissed" = true;
    "browser.contentanalysis.default_result" = 0;
    "browser.contentanalysis.enabled" = false;
    "browser.contentblocking.category" = "strict";
    "browser.contentblocking.report.lockwise.enabled" = false;
    "browser.contentblocking.report.lockwise.how_it_works.url" = "";
    "browser.crashReports.unsubmittedCheck.enabled" = false;
    "browser.discovery.enabled" = false;
    "browser.download.always_ask_before_handling_new_types" = true;
    "browser.download.open_pdf_attachments_inline" = true;
    "browser.download.start_downloads_in_tmp_dir" = true;
    "browser.formfill.enable" = false;
    "browser.helperApps.deleteTempFileOnExit" = true;
    "browser.newtabpage.activity-stream.feeds.telemetry" = false;
    "browser.newtabpage.activity-stream.telemetry" = false;
    "browser.preferences.moreFromMozilla" = false;
    "browser.privatebrowsing.forceMediaMemoryCache" = true;
    "browser.profiles.enabled" = true;
    "browser.safebrowsing.allowOverride" = true;
    "browser.safebrowsing.blockedURIs.enabled" = false;
    "browser.safebrowsing.downloads.enabled" = false;
    "browser.safebrowsing.downloads.remote.block_dangerous" = false;
    "browser.safebrowsing.downloads.remote.block_potentially_unwanted" = false;
    "browser.safebrowsing.downloads.remote.block_uncommon" = false;
    "browser.safebrowsing.downloads.remote.enabled" = false;
    "browser.safebrowsing.downloads.remote.timeout_ms" = 0;
    "browser.safebrowsing.downloads.remote.url" = "";
    "browser.safebrowsing.malware.enabled" = false;
    "browser.safebrowsing.phishing.enabled" = false;
    "browser.safebrowsing.provider.google.gethashURL" = "";
    "browser.safebrowsing.provider.google.updateURL" = "";
    "browser.safebrowsing.provider.google4.gethashURL" = "";
    "browser.safebrowsing.provider.google4.updateURL" = "";
    "browser.safebrowsing.provider.google5.gethashURL" = "";
    "browser.safebrowsing.provider.google5.updateURL" = "";
    "browser.safebrowsing.provider.mozilla.gethashURL" = "";
    "browser.safebrowsing.provider.mozilla.updateURL" = "";
    "browser.search.separatePrivateDefault.ui.enabled" = true;
    "browser.search.serpEventTelemetryCategorization.enabled" = false;
    "browser.search.suggest.enabled" = false;
    "browser.search.update" = false;
    "browser.sessionstore.interval" = 60000;
    "browser.sessionstore.privacy_level" = 2;
    "browser.shell.checkDefaultBrowser" = false;
    "browser.startup.blankWindow" = true;
    "browser.startup.homepage" = "about:blank";
    "browser.startup.page" = 3;
    "browser.tabs.crashReporting.sendReport" = false;
    "browser.tabs.loadInBackground" = true;
    "browser.tabs.tabMinWidth" = 120;
    "browser.toolbars.bookmarks.visibility" = "never";
    "browser.urlbar.addons.featureGate" = false;
    "browser.urlbar.clipboard.featureGate" = false;
    "browser.urlbar.fakespot.featureGate" = false;
    "browser.urlbar.groupLabels.enabled" = false;
    "browser.urlbar.mdn.featureGate" = false;
    "browser.urlbar.pocket.featureGate" = false;
    "browser.urlbar.quickactions.enabled" = false;
    "browser.urlbar.quicksuggest.enabled" = false;
    "browser.urlbar.shortcuts.quickactions" = false;
    "browser.urlbar.speculativeConnect.enabled" = false;
    "browser.urlbar.suggest.bookmark" = true;
    "browser.urlbar.suggest.calculator" = true;
    "browser.urlbar.suggest.clipboard" = false;
    "browser.urlbar.suggest.engines" = false;
    "browser.urlbar.suggest.history" = true;
    "browser.urlbar.suggest.openpage" = false;
    "browser.urlbar.suggest.searches" = false;
    "browser.urlbar.suggest.trending" = false;
    "browser.urlbar.suggest.weather" = false;
    "browser.urlbar.suggest.yelp" = false;
    "browser.urlbar.trending.featureGate" = false;
    "browser.urlbar.trimHttps" = true;
    "browser.urlbar.unitConversion.enabled" = true;
    "browser.urlbar.untrimOnUserInteraction.featureGate" = true;
    "browser.urlbar.update2.engineAliasRefresh" = true;
    "browser.urlbar.weather.featureGate" = false;
    "browser.urlbar.weather.ignoreVPN" = false;
    "browser.urlbar.yelp.featureGate" = false;
    "browser.vpn_promo.enabled" = false;
    "browser.xul.error_pages.expert_bad_cert" = true;
    "captivedetect.canonicalURL" = "";
    "datareporting.healthreport.uploadEnabled" = false;
    "datareporting.policy.dataSubmissionEnabled" = false;
    "datareporting.usage.uploadEnabled" = false;
    "devtools.accessibility.enabled" = false;
    "dom.battery.enabled" = false;
    # "dom.prefetch_dns_for_anchor_http_document" = true;
    # "dom.prefetch_dns_for_anchor_https_document" = true;
    "dom.push.enabled" = false;
    "dom.push.userAgentID" = "";
    "dom.security.unexpected_system_load_telemetry_enabled" = false;
    "editor.truncate_user_pastes" = false;
    "extensions.abuseReport.enabled" = false;
    "extensions.autoDisableScopes" = 0;
    "extensions.formautofill.addresses.enabled" = false;
    "extensions.formautofill.creditCards.enabled" = false;
    "extensions.getAddons.link.url" = "";
    "extensions.getAddons.search.browseURL" = "";
    "extensions.getAddons.showPane" = false;
    "extensions.htmlaboutaddons.recommendations.enabled" = false;
    "extensions.update.autoUpdateDefault" = false;
    "extensions.update.enabled" = false;
    "gfx.canvas.accelerated.cache-items" = 8192;
    "gfx.canvas.accelerated.cache-size" = 512;
    "gfx.content.skia-font-cache-size" = 20;
    "gfx.webrender.quality.force-subpixel-aa-where-possible" = true;
    "identity.fxaccounts.autoconfig.uri" = "";
    "identity.fxaccounts.enabled" = false;
    "image.mem.decode_bytes_at_a_time" = 32768;
    "layout.css.prefers-color-scheme.content-override" = 0;
    "media.autoplay.default" = 1;
    "media.block-autoplay-until-in-foreground" = true;
    "media.cache_readahead_limit" = 7200;
    "media.cache_resume_threshold" = 3600;
    "media.memory_cache_max_size" = 65536;
    "messaging-system.askForFeedback" = false;
    "messaging-system.rsexperimentloader.enabled" = false;
    "network.IDN_show_punycode" = true;
    "network.captive-portal-service.enabled" = false;
    "network.connectivity-service.enabled" = false;
    "network.cookie.sameSite.laxByDefault" = true;
    "network.cookie.sameSite.noneRequiresSecure" = true;
    "network.cookie.sameSite.schemeful" = true;
    # "network.dns.echconfig.enabled" = true;
    # "network.dns.echconfig.fallback_to_origin_when_all_failed" = false;
    # "network.dns.http3_echconfig.enabled" = true;
    # "network.dnsCacheExpiration" = 3600;
    "network.http.connection-timeout" = 20;
    "network.http.max-connections" = 1800;
    "network.http.max-persistent-connections-per-server" = 10;
    "network.http.max-urgent-start-excessive-connections-per-host" = 5;
    "network.http.pacing.requests.enabled" = false;
    "network.http.speculative-parallel-limit" = 0;
    # No connections to sites you haven't asked for: no predictor,
    # link prefetching or preconnecting (also the NetworkPrediction
    # policy below, which covers DNS prefetch and prefetch-next).
    "network.preconnect" = false;
    "network.predictor.enable-hover-on-ssl" = false;
    "network.predictor.enable-prefetch" = false;
    "network.predictor.enabled" = false;
    "network.ssl_tokens_cache_capacity" = 10240;
    "network.trr.allow-rfc1918" = false;
    "network.trr.confirmation_telemetry_enabled" = false;
    "network.trr.mode" = 5;
    "pdfjs.disabled" = false;
    "pdfjs.enableScripting" = false;
    "permissions.default.desktop-notification" = 2;
    "permissions.default.geo" = 2;
    "permissions.manager.defaultsUrl" = "";
    "privacy.antitracking.isolateContentScriptResources" = true;
    # Wipe cookies + site storage on exit, except the Cookies.Allow
    # policy list below. Cache, history and open tabs are kept (cache
    # for speed, history/session for restore).
    "privacy.sanitize.sanitizeOnShutdown" = true;
    "privacy.clearOnShutdown_v2.browsingHistoryAndDownloads" = false;
    "privacy.clearOnShutdown_v2.cache" = false;
    "privacy.clearOnShutdown_v2.cookiesAndStorage" = true;
    "privacy.clearOnShutdown_v2.formdata" = false;
    "privacy.clearOnShutdown_v2.siteSettings" = false;
    "privacy.globalprivacycontrol.enabled" = true;
    "privacy.globalprivacycontrol.functionality.enabled" = true;
    "privacy.purge_trackers.enabled" = true;
    # --- Fingerprinting: hardened FPP instead of RFP -----------------
    # RFP stays off (forced UTC + light mode). FPP gets every RFP target
    # except those two, so it spoofs/normalizes almost everything RFP does.
    # Canvas is silently randomized instead of prompted/blanked: blank
    # canvas reads are what broke Google sign-in with CanvasBlocker.
    "privacy.resistFingerprinting" = false;
    "privacy.resistFingerprinting.pbmode" = false;
    "privacy.fingerprintingProtection" = true;
    "privacy.fingerprintingProtection.pbmode" = true;
    "privacy.fingerprintingProtection.overrides" = lib.concatStringsSep "," [
      "+AllTargets"
      "-CSSPrefersColorScheme" # keep real dark/light preference
      "-JSDateTimeUTC" # keep real timezone
      "-CanvasImageExtractionPrompt" # randomize, don't prompt
      "-CanvasExtractionBeforeUserInputIsBlocked"
    ];
    # Rotate the canvas/audio noise key daily, not just per session.
    "privacy.resistFingerprinting.randomization.daily_reset.enabled" = true;
    "privacy.resistFingerprinting.randomization.daily_reset.private.enabled" = true;
    "privacy.trackingprotection.emailtracking.data_collection.enabled" = false;
    "privacy.trackingprotection.lower_network_priority" = true;
    "privacy.userContext.ui.enabled" = true;
    # Revocation via CRLite (local, pushed filters) instead of live
    # OCSP: no per-site leak to the CA, no handshake latency, and no
    # hard-fail breakage now that Let's Encrypt dropped OCSP.
    # The old value 2 meant "EV certs only", so OCSP barely ran anyway.
    "security.pki.crlite_mode" = 2;
    "security.OCSP.enabled" = 0;
    "security.OCSP.require" = false;
    "security.ssl.enable_ocsp_must_staple" = true;
    "security.ssl.enable_ocsp_stapling" = true;
    "security.app_menu.recordEventTelemetry" = false;
    "security.cert_pinning.enforcement_level" = 2;
    "security.certerrors.mitm.auto_enable_enterprise_roots" = false;
    "security.certerrors.mitm.priming.enabled" = false;
    "security.certerrors.recordEventTelemetry" = false;
    "security.csp.reporting.enabled" = false;
    "security.enterprise_roots.enabled" = false;
    "security.insecure_connection_text.enabled" = true;
    "security.insecure_connection_text.pbmode.enabled" = true;
    "security.protectionspopup.recordEventTelemetry" = false;
    "security.remote_settings.crlite_filters.enabled" = true;
    "security.sandbox.gpu.level" = 1;
    "security.ssl.require_safe_negotiation" = true;
    "security.ssl.treat_unsafe_negotiation_as_broken" = true;
    "security.tls.enable_0rtt_data" = false;
    "signon.autofillForms" = false;
    "signon.autofillForms.autocompleteOff" = true;
    "signon.autofillForms.http" = false;
    "signon.autologin.proxy" = false;
    "signon.firefoxRelay.feature" = "";
    "signon.generation.enabled" = false;
    "signon.management.page.breach-alerts.enabled" = false;
    "signon.management.page.breachAlertUrl" = "";
    "signon.privateBrowsingCapture.enabled" = false;
    "signon.recipes.remoteRecipes.enabled" = false;
    "signon.rememberSignons" = false;
    "signon.schemeUpgrades" = true;
    "signon.showAutoCompleteFooter" = true;
    "toolkit.coverage.endpoint.base" = "";
    "toolkit.coverage.opt-out" = true;
    "toolkit.telemetry.archive.enabled" = false;
    "toolkit.telemetry.bhrPing.enabled" = false;
    "toolkit.telemetry.coverage.opt-out" = true;
    "toolkit.telemetry.enabled" = false;
    "toolkit.telemetry.firstShutdownPing.enabled" = false;
    "toolkit.telemetry.newProfilePing.enabled" = false;
    "toolkit.telemetry.server" = "data:,";
    "toolkit.telemetry.shutdownPingSender.enabled" = false;
    "toolkit.telemetry.unified" = false;
    "toolkit.telemetry.updatePing.enabled" = false;
    "view_source.wrap_long_lines" = true;
    # --- Hardening -------------------------------------------------
    # HTTPS-only everywhere, no silent HTTP fallback probe.
    "dom.security.https_only_mode" = true;
    "dom.security.https_only_mode_send_http_background_request" = false;
    "security.mixed_content.block_display_content" = true;
    # No HTTP-auth prompts from cross-origin subresources (phishing).
    "network.auth.subresource-http-auth-allow" = 1;
    # Cross-origin Referer: send scheme+host+port only.
    "network.http.referer.XOriginTrimmingPolicy" = 2;
    # Send a Referer only when the full hostname matches (same-origin);
    # cross-origin requests get none. Enforced even if the site sets a
    # looser Referrer-Policy. Can break some CSRF checks / payment flows.
    "network.http.referer.XOriginPolicy" = 2;
    # WebRTC: don't expose LAN/VPN-bypassing addresses.
    "media.peerconnection.ice.default_address_only" = true;
    "media.peerconnection.ice.no_host" = true;
    # Belt-and-braces with the NetworkPrediction policy.
    "browser.places.speculativeConnect.enabled" = false;
    "network.dns.disablePrefetch" = true;
    "network.dns.disablePrefetchFromHTTPS" = true;
    "network.prefetch-next" = false;
    # Only load extensions from the profile + app dirs (Nix installs
    # into the profile), not system-wide/sideload locations.
    "extensions.enabledScopes" = 5;
    "browser.download.manager.addToRecentDocs" = false;

    # --- Media -----------------------------------------------------
    # Picture-in-Picture, plus the toggle button over videos.
    "media.videocontrols.picture-in-picture.enabled" = true;
    "media.videocontrols.picture-in-picture.video-toggle.enabled" = true;
    # DRM (Widevine) for Netflix, Spotify, etc.
    "media.eme.enabled" = true;
    "media.gmp-widevinecdm.enabled" = true;
    # OpenH264 for WebRTC H.264 (screen sharing on Discord etc.).
    "media.gmp-gmpopenh264.enabled" = true;
    # LibreWolf disables the plugin updater, but Widevine and OpenH264
    # are downloaded through it (from Mozilla/Google), so it must be on.
    "media.gmp-manager.updateEnabled" = true;

    # Don't pop up "translate this page?" for foreign-language pages.
    "browser.translations.automaticallyPopup" = false;

    # --- Performance (Iris Xe, intel-media-driver) ------------------
    "media.ffmpeg.vaapi.enabled" = true;
    "content.notify.interval" = 100000;
    "browser.cache.jsbc_compression_level" = 3;
    "browser.sessionhistory.max_total_viewers" = 4;
    "browser.tabs.unloadOnLowMemory" = true;

    "librewolf.webgl.prompt" = true;
    "librewolf.webgl.prompt.hide" = true;
    "image.jxl.enabled" = true;
  };

  # LibreWolf profiles (dirs under ~/.librewolf). The locked prefs above
  # are global and apply to all of them.
  profileNames = [
    config.home.username
    "work"
  ];

  # Extensions + search engines shared by every profile.
  sharedProfile = {
    extensions = {
      force = true;
      packages = with pkgs.nur.repos.rycee.firefox-addons; [
        bitwarden
        darkreader
        ublock-origin
        sponsorblock
        multi-account-containers
      ];
    };

    search.force = true;
    search.default = "gooogle";

    search.engines = {
      gooogle = {
        name = "Gooogle";
        metaData.alias = "@g";
        urls = [
          {
            template = "https://www.google.com/search";
            params = [
              {
                name = "q";
                value = "{searchTerms}";
              }
            ];
          }
        ];
        definedAliases = [ "@g" ];
        icon = "https://www.google.com/favicon.ico";
        updateInterval = 24 * 60 * 60 * 1000; # every day
      };

      nix-packages = {
        name = "Nix Packages";
        urls = [
          {
            template = "https://search.nixos.org/packages";
            params = [
              {
                name = "type";
                value = "packages";
              }
              {
                name = "query";
                value = "{searchTerms}";
              }
            ];
          }
        ];
        definedAliases = [ "@np" ];
        icon = "https://search.nixos.org/favicon.png";
        updateInterval = 24 * 60 * 60 * 1000; # every day
      };

      nix-options = {
        name = "Nix Options";
        urls = [
          {
            template = "https://search.nixos.org/options";
            params = [
              {
                name = "type";
                value = "options";
              }
              {
                name = "query";
                value = "{searchTerms}";
              }
            ];
          }
        ];
        definedAliases = [ "@no" ];
        icon = "https://search.nixos.org/images/nixos-logomark-default-gradient-none.svg";
        updateInterval = 24 * 60 * 60 * 1000; # every day
      };

      my-nixos = {
        name = "My NixOS";
        urls = [
          {
            template = "https://mynixos.com/search";
            params = [
              {
                name = "q";
                value = "{searchTerms}";
              }
            ];
          }
        ];
        definedAliases = [ "@mn" ];
        icon = "https://mynixos.com/favicon.ico";
        updateInterval = 24 * 60 * 60 * 1000; # every day
      };

      nix-wiki = {
        name = "Nix Wiki";
        urls = [
          {
            template = "https://wiki.nixos.org/index.php?search={searchTerms}";
          }
        ];
        icon = "https://wiki.nixos.org/favicon.ico";
        updateInterval = 24 * 60 * 60 * 1000; # every day
        definedAliases = [ "@nw" ];
      };

      github = {
        name = "Github";
        urls = [ { template = "https://github.com/search?q={searchTerms}"; } ];
        icon = "https://github.com/favicon.ico";
        updateInterval = 24 * 60 * 60 * 1000; # every day
        definedAliases = [ "@gh" ];
      };

      docker-hub = {
        name = "Docker Hub";
        urls = [
          {
            template = "https://hub.docker.com/search";
            params = [
              {
                name = "q";
                value = "{searchTerms}";
              }
            ];
          }
        ];
        definedAliases = [ "@dh" ];
        icon = "https://hub.docker.com/favicon.ico";
        updateInterval = 24 * 60 * 60 * 1000; # every day
      };

      youtube = {
        name = "YouTube";
        urls = [
          {
            template = "https://www.youtube.com/results?search_query={searchTerms}";
          }
        ];
        icon = "https://www.youtube.com/favicon.ico";
        updateInterval = 24 * 60 * 60 * 1000; # every day
        definedAliases = [ "@yt" ];
      };

      # Disable these
      "bing".metaData.hidden = true;
      "ebay".metaData.hidden = true;
      "amazon.com".metaData.hidden = true;
      "wikipedia (en)".metaData.hidden = true;
    };
  };

  # The addon ids of every extension package of every profile.
  allowedAddonIds = lib.unique (
    lib.concatMap (
      name: map (p: p.addonId) config.programs.librewolf.profiles.${name}.extensions.packages
    ) profileNames
  );
in
{
  programs.librewolf = {
    enable = true;

    profiles.${config.home.username} = sharedProfile // {
      name = config.home.username;
      isDefault = true;
      id = 0;

      containersForce = true;

      containers = {
        Personal = {
          color = "blue";
          icon = "fingerprint";
          id = 1;
        };

        Work = {
          color = "orange";
          icon = "fingerprint";
          id = 2;
        };

        "NS0" = {
          color = "red";
          icon = "fingerprint";
          id = 3;
        };

        "NS1" = {
          color = "red";
          icon = "fingerprint";
          id = 4;
        };

        "NS2" = {
          color = "red";
          icon = "fingerprint";
          id = 5;
        };

        "NS3" = {
          color = "red";
          icon = "fingerprint";
          id = 6;
        };

        "NS4" = {
          color = "red";
          icon = "fingerprint";
          id = 7;
        };

        "NS5" = {
          color = "red";
          icon = "fingerprint";
          id = 8;
        };
      };
    };

    # Separate cookies, logins, history and extension data from the
    # personal profile. Open with: librewolf -P work
    profiles.work = sharedProfile // {
      name = "work";
      isDefault = false;
      id = 1;
    };
  };

  programs.librewolf = {
    policies = {
      BackgroundAppUpdate = false;
      BlockAboutConfig = false;
      DefaultDownloadDirectory = "\${home}/Downloads";
      AutofillCreditCardEnabled = false;
      AutofillAddressEnabled = false;
      DisableAccounts = true;
      DisableAppUpdate = true;
      DisableFeedbackCommands = true;
      DisableFirefoxAccounts = true;
      DisableFirefoxStudies = true;
      # DisableRemoteImprovements = true;
      DisableSetDesktopBackground = true;
      DisableFormHistory = true;
      DisplayBookmarksToolbar = false;
      DisableMasterPasswordCreation = true;
      DisablePocket = true;
      DisableTelemetry = true;
      DontCheckDefaultBrowser = true;
      ManualAppUpdateOnly = true;
      ExtensionUpdate = false;
      # Only the extensions that Nix installs (the profile lists above, plus
      # what other modules add to them, such as Stylix's Firefox Color) can
      # be installed or stay installed. Anything else is blocked, also when
      # a page or an installer offers it.
      ExtensionSettings = {
        "*" = {
          installation_mode = "blocked";
          blocked_install_message = "Extensions are managed in home/orbit/apps/browsers/librewolf.nix.";
        };
      }
      // lib.genAttrs allowedAddonIds (_: {
        installation_mode = "allowed";
      });
      EnableTrackingProtection = {
        Value = true;
        Fingerprinting = true;
        Cryptomining = true;
        Locked = true;
      };
      NetworkPrediction = false;
      # NoDefaultBookmarks = true;
      OfferToSaveLogins = false;
      OfferToSaveLoginsDefault = false;
      OverrideFirstRunPage = "about:blank";
      OverridePostUpdatePage = "about:blank";
      PasswordManagerEnabled = false;
      PostQuantumKeyAgreementEnabled = true;
      TranslateEnabled = false;
      FirefoxHome = {
        Search = false;
        TopSites = false;
        SponsoredTopSites = false;
        Highlights = false;
        Pocket = false;
        SponsoredPocket = false;
        Snippets = false;
        Locked = true;
      };
      SearchSuggestEnabled = false;
      Permissions = {
        Notifications = {
          BlockNewRequests = true;
          Locked = true;
        };
        Location = {
          BlockNewRequests = true;
          Locked = true;
        };
      };
      ShowHomeButton = false;
      StartDownloadsInTempDirectory = true;
      # Sites whose cookies survive the on-exit wipe (stay logged in).
      # Entries are origins; Google sign-in lives on accounts.google.com
      # and is shared by every Google product, so it must be listed.
      Cookies = {
        Allow = [
          # Google (one login for Gmail, Drive, Calendar, YouTube, ...)
          "https://google.com"
          "https://www.google.com"
          "https://accounts.google.com"
          "https://myaccount.google.com"
          "https://mail.google.com"
          "https://drive.google.com"
          "https://docs.google.com"
          "https://calendar.google.com"
          "https://meet.google.com"
          "https://photos.google.com"
          "https://gemini.google.com"
          "https://youtube.com"
          "https://www.youtube.com"
          "https://music.youtube.com"

          # Dev
          "https://github.com"
          "https://gitlab.com"
          "https://codeberg.org"
          "https://stackoverflow.com"
          "https://discourse.nixos.org"

          # AI
          "https://claude.ai"
          "https://chatgpt.com"

          # Chat
          "https://discord.com"
          "https://web.whatsapp.com"
          "https://web.telegram.org"
          "https://app.slack.com"

          # Media / social
          "https://www.netflix.com"
          "https://www.reddit.com"
          "https://x.com"
          "https://www.linkedin.com"

          # Microsoft (Outlook/Office/Teams share login.microsoftonline.com)
          "https://login.microsoftonline.com"
          "https://login.live.com"
          "https://outlook.live.com"
          "https://outlook.office.com"
        ];
      };
    };
  };

  # Launcher entry for the work profile; runs alongside the personal one.
  xdg.desktopEntries.librewolf-work = {
    name = "LibreWolf (Work)";
    genericName = "Web Browser";
    exec = "librewolf -P work %U";
    icon = "librewolf";
    terminal = false;
    categories = [
      "Network"
      "WebBrowser"
    ];
    settings.StartupWMClass = "librewolf";
  };

  # Read by LibreWolf's autoconfig after its own librewolf.cfg, so these
  # locks win over LibreWolf defaults.
  home.file.".librewolf/librewolf.overrides.cfg".text = ''
    // Generated by Home Manager from home/orbit/apps/browsers/librewolf.nix.
    // Do not edit: changes are overwritten on the next switch.
    ${lib.concatStrings (
      lib.mapAttrsToList (
        name: value: "lockPref(${builtins.toJSON name}, ${builtins.toJSON value});\n"
      ) lockedPrefs
    )}
  '';

  # prefs.js keeps user values forever, so a pref that was once set (by an
  # old user.js or by hand) shadows the lock's absence after it's dropped
  # from Nix. Strip every managed key, plus keys retired from this file,
  # whenever the browser isn't running. A copy is kept in prefs.js.nix-bak.
  home.activation.librewolfPrunePrefs =
    let
      retiredPrefs = [
        "browser.search.isUS"
        "distribution.searchplugins.defaultLocale"
        "dom.prefetch_dns_for_anchor_https_document"
        "extensions.update.url"
        "general.useragent.locale"
        "network.dnsCacheExpiration"
        "privacy.globalprivacycontrol.enable"
        "privacy.resistFingerprinting.letterboxing"
      ];
      patterns = pkgs.writeText "librewolf-managed-prefs" (
        lib.concatMapStrings (name: "user_pref(${builtins.toJSON name},\n") (
          lib.attrNames lockedPrefs ++ retiredPrefs
        )
      );
      grep = "${pkgs.gnugrep}/bin/grep";
    in
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      for profile in ${lib.escapeShellArgs profileNames}; do
        dir=${lib.escapeShellArg "${config.home.homeDirectory}/.librewolf"}/$profile
        prefs=$dir/prefs.js
        # While running, Firefox holds a "lock -> IP:+PID" symlink in the
        # profile and rewrites prefs.js on exit, so editing it then would
        # be undone. A stale lock (after a crash) points at a dead PID.
        running=
        if lock=$(readlink "$dir/lock" 2>/dev/null); then
          kill -0 "''${lock##*+}" 2>/dev/null && running=1
        fi
        if [[ -f "$prefs" && -z "$running" ]] \
           && ${grep} -qF -f ${patterns} "$prefs"; then
          run cp -p "$prefs" "$prefs.nix-bak"
          if [[ ! -v DRY_RUN ]]; then
            ${grep} -vF -f ${patterns} "$prefs.nix-bak" > "$prefs" || true
          fi
          verboseEcho "librewolf: pruned Nix-managed prefs from $profile/prefs.js"
        fi
      done
    '';
}

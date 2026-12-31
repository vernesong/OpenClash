// Extracted from luasrc/view/openclash/oixcloud.htm - edit this file, not the template.
// <%:...%> markers and <%=...%> islands are rendered server-side by the translate_js action.

//<![CDATA[
  var oix_plan = document.getElementById('oix-plan');
  var oixFields = {
    plan: oix_plan,
    plan_time: document.getElementById('oix-plantime'),
    money: document.getElementById('oix-money'),
    aff_money: document.getElementById('oix-affmoney'),
    today_used: document.getElementById('oix-today-used'),
    used: document.getElementById('oix-used'),
    unused: document.getElementById('oix-unused'),
    traffic: document.getElementById('oix-traffic'),
    integral: document.getElementById('oix-integral')
  };
  var obj = document.getElementById("additional");
  var oix_it = document.getElementById("oix_it");
  var oix_container = document.getElementById("oix-announcement");
  var oix_banner = document.getElementById("oix-announcement-banner");
  var oix_content = document.getElementById("oix-announcement-content");
  var showmore=1;

  document.addEventListener('DOMContentLoaded', function() {
      DarkModeDetector.init();
      obj.classList.remove('collapsed');
      obj.classList.add('expanded');
  });

  // open the cover on its own; slow or failed data requests must not trap the card
  var oixCollapseTimer = setTimeout(collapseCard, 2000);

  var oixPoller = null;
  var oixInfoRequest = 0;
  var oixUsageDay, oixUsageUpdated, oixExpiryTimer, oixUsageOffset = 0;
  function oixUsageNow() { return Date.now() + oixUsageOffset; }
  function expireOixUsage() {
    clearTimeout(oixExpiryTimer);
    var now = oixUsageNow(), start = oixUsageUpdated * 1000;
    var end = Math.min(start + 900000, (oixUsageDay + 1) * 86400000 - 28800000);
    if (oixUsageDay === oixAccountDay() && start > 0 && start <= now && now < end) {
      oixExpiryTimer = setTimeout(expireOixUsage, end - now);
      return;
    }
    ['today_used', 'used', 'unused'].forEach(function(key) {
      oixFields[key].textContent = oixFields[key].title = '--';
    });
  }
  function oixAccountDay() { return Math.floor((oixUsageNow() + 28800000) / 86400000); }
  var announcementShown = false;

  function renderOixFields(info) {
    oixUsageOffset = info && typeof info.usage_now === 'number' ? info.usage_now * 1000 - Date.now() : 0;
    Object.keys(oixFields).forEach(function(key) {
      var field = oixFields[key];
      var value = info && info[key] != null ? String(info[key]) : '';
      if (key === 'today_used' && info) {
        oixUsageDay = info.usage_day;
        oixUsageUpdated = info.usage_updated;
        if (oixUsageDay !== oixAccountDay() || !value) value = '--';
      }
      if (key === 'plan' && info && info.selected_team_label) {
        value = value ? value + ' · ' + info.selected_team_label : info.selected_team_label;
      }
      field.textContent = value;
      field.title = value;
    });
    if (info) expireOixUsage();
    else clearTimeout(oixExpiryTimer);
  }

  // The invalid token replaces account fields with an inline message; collapsing the
  // cover keeps the data side visible and blocks further check-in requests.
  function showOixInvalid(message) {
    clearTimeout(oixCollapseTimer);
    renderOixFields(null);
    var card = document.getElementById('card');
    if (card) card.classList.add('oix-invalid');
    if (oix_plan) {
      oix_plan.classList.remove('oc-hidden');
      oix_plan.textContent = message || '<%:Sign-in token is invalid or expired, please sign in again%>';
      oix_plan.title = oix_plan.textContent;
    }
    if (oix_container) oix_container.classList.add('oc-hidden');
    var checkin = document.querySelector('.oix-btn-container .btn');
    if (checkin) checkin.disabled = true;
    collapseCard();
  }

  function oixHandleAuthFailure(x, status) {
    stopOixPoll();
    if (x && ApiCredentialManager.isAuthFailure(x, status)) return;
    var wasValid = OixAuth.isValid();
    if (x) OixAuth.fail(OixAuth.messageFrom(x, status), true);
    if (!wasValid || !x) showOixInvalid(OixAuth.message);
  }

  if (typeof OixAuth !== 'undefined' && typeof OixAuth.onInvalid === 'function') {
    OixAuth.onInvalid(function(message) {
      stopOixPoll();
      showOixInvalid(message);
    });
  }

  function oixPollRefresh() {
    if (!ApiCredentialManager.isValid()) return;
    if (!OixAuth.isValid()) { oixHandleAuthFailure(); return; }
    expireOixUsage();
    var request = ++oixInfoRequest;
    ApiCredentialManager.get('<%=luci.dispatcher.build_url("admin", "services", "openclash", "oix_info")%>', null, function(x, status) {
      if (request !== oixInfoRequest) return;
      if (ApiCredentialManager.isAuthFailure(x, status)) {
        stopOixPoll();
        return;
      }
      if (OixAuth.isAuthFailure(x, status)) {
        oixHandleAuthFailure(x, status);
        return;
      }
      if (x && x.status === 200 && status && status.result && typeof status.result === 'object') {
        renderOixFields(status.result);
        stopOixPoll();
        if (!document.hidden) startOixPoll();
        if (!announcementShown && status.result.announcement) {
          announcementShown = true;
          loadOixAnnouncement(status.result.announcement);
        } else if (!announcementShown && oix_container) {
          oix_container.classList.add('oc-hidden');
        }
        if (showmore) collapseCard();
        else expandCard();
      } else {
        if (status && status.code === 'team_unavailable') {
          renderOixFields(null);
        }
        expandCard();
      }
    });
  }

  oixPollRefresh();

  function oixPollDelay() {
    var remaining = 86400000 - (oixUsageNow() + 28800000) % 86400000;
    var untilExpiry = (Number(oixUsageUpdated) + 900) * 1000 - oixUsageNow();
    return Math.min(60000, remaining, untilExpiry > 0 ? untilExpiry : 60000);
  }

  function startOixPoll() {
    if (!ApiCredentialManager.isValid() || !OixAuth.isValid()) return;
    if (oixPoller && oixPoller.isRunning()) return;
    if (!oixPoller) {
      oixPoller = ApiCredentialManager.createPoller(function(next) {
        if (document.hidden) { next(oixPollDelay()); return; }
        oixPollRefresh();
        next(oixPollDelay());
      }, { interval: oixPollDelay });
    }
    oixPoller.startAfter(oixPollDelay());
  }

  function stopOixPoll() {
    if (oixPoller) {
      oixPoller.stop();
      oixPoller = null;
    }
  }

  document.addEventListener('visibilitychange', function() {
    if (document.hidden) {
      stopOixPoll();
    } else {
      startOixPoll();
      oixPollRefresh();
    }
  });

  startOixPoll();
  if (document.hidden) stopOixPoll();

  function loadOixAnnouncement(announcement) {
    if (!oix_container || !oix_banner || !oix_content) return;

    var content = window.OCMarkdown && OCMarkdown.announcementContent &&
        OCMarkdown.announcementContent(announcement);
    if (!content) return;
    content.querySelectorAll('br, img').forEach(function(node) {
        node.replaceWith(document.createTextNode(node.alt || ' '));
    });
    var result = Array.prototype.map.call(content.childNodes, function(node) {
        return node.textContent;
    }).join(' ').replace(/\s+/g, ' ').trim();

    if (!result) {
        oix_container.classList.add('oc-hidden');
        return;
    }

    if (announcement.date) result = announcement.date + ': ' + result;
    oix_plan.classList.add('oc-hidden');
    oix_container.classList.remove('oc-hidden');

    var oixAnimator = new AnnouncementAnimator({
        bannerElement: oix_banner,
        contentElement: oix_content,
        announcements: [result],
        isRandomTips: false,
        loopDelay: 2000,
    });

    oixAnimator.init();

    window.addEventListener('beforeunload', function() {
        oixAnimator.destroy();
    });

    setTimeout(function() {
        oix_plan.classList.remove('oc-hidden');
        oix_container.classList.add('oc-hidden');
        oixAnimator.destroy();
    }, 1000 * 60);
  }

  function oix_checkin_btn(btn)
  {
    if (btn && btn.disabled) return;
    if (!ApiCredentialManager.isValid() || !OixAuth.isValid()) return;
    if (btn) btn.disabled = true;
    ApiCredentialManager.get('<%=luci.dispatcher.build_url("admin", "services", "openclash", "oix_checkin")%>', null, function(x, status) {
      if (btn) btn.disabled = false;
      if (ApiCredentialManager.isAuthFailure(x, status)) {
        stopOixPoll();
        return;
      }
      if (OixAuth.isAuthFailure(x, status)) {
        oixHandleAuthFailure(x, status);
        return;
      }
      if (x && x.status === 200 && status && status.result && typeof status.result === 'object') {
        if (status.result.ret == 200 && status.result.data) {
          ocToast("<%:oixCloud check-in succeeded:%> " + status.result.data.checkin, 'success');
          oixPollRefresh();
        }
        else if (status.result.msg) {
          ocToast("<%:oixCloud check-in failed:%> " + status.result.msg, 'error');
        }
        else {
          ocToast("<%:oixCloud check-in failed, please try again later%>", 'error');
        }
      }
      else {
        ocToast("<%:oixCloud check-in failed, please try again later%>", 'error');
      }
    });
  }

  function web_oix()
  {
    window.open('https://oixcloud.com/');
  }

  function show_more()
  {
    if (obj.classList.contains('expanded')) {
      collapseCard();
      showmore = 1;
    }
    else {
      if (oix_plan.textContent != "") {
        expandCard();
        showmore = 0;
      }
      else {
        web_oix();
      }
    }
  }

  function randomizeSlogan()
  {
    var rdmdl = Math.floor(Math.random() * 6) + 1;
    if (rdmdl == 1) {
      oix_it.innerHTML = '<%:Simple and trustworthy%>';
    }
    if (rdmdl == 2) {
      oix_it.innerHTML = '<%:Cross-platform Support%>';
    }
    if (rdmdl == 3) {
      oix_it.innerHTML = '<%:Global Acceleration Network%>';
    }
    if (rdmdl == 4) {
      oix_it.innerHTML = '<%:Easy to Use%>';
    }
    if (rdmdl == 5) {
      oix_it.innerHTML = '<%:Intelligent Shunting%>';
    }
    if (rdmdl == 6) {
      oix_it.innerHTML = '<%:Perfect Technical Support%>';
    }
  }

  function expandCard()
  {
    var wasExpanded = obj.classList.contains('expanded');
    if (!wasExpanded) {
      obj.classList.add('expanded');
      obj.classList.remove('collapsed');
      randomizeSlogan();
    }
  }

  function collapseCard()
  {
    if (!obj.classList.contains('collapsed')) {
      obj.classList.add('collapsed');
      obj.classList.remove('expanded');
    }
  }

//]]>

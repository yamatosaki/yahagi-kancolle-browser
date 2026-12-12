import 'dart:convert';

import '../capture/game_capture_path_catalog.dart';

final String nativeGameCaptureScript = buildNativeGameCaptureScript();
const captureSessionIdPlaceholder = '__YAHAGI_CAPTURE_SESSION_ID__';

String buildNativeGameCaptureScript() {
  final paths = GameCapturePathCatalog.all.toList(growable: false)..sort();
  final encodedPaths = jsonEncode(paths);
  return '''
(() => {
  'use strict';

  const newTargetPaths = new Set($encodedPaths);
  window.__yahagiTargetPaths = newTargetPaths;

  if (window.__yahagiMobileNativeCaptureInstalled === true) return;
  window.__yahagiMobileNativeCaptureInstalled = true;
  // Fixed for this document: late responses must retain their original session.
  const captureSessionId = '$captureSessionIdPlaceholder';
  const captureDocumentStartedAtEpochMs =
    typeof performance === 'object' && Number.isFinite(performance.timeOrigin)
      ? performance.timeOrigin : Date.now();
  const captureDocumentId = String(captureDocumentStartedAtEpochMs) + ':' +
    Math.random().toString(36).slice(2);

  const targetPrefix = '/kcsapi/';
  const targetPaths = newTargetPaths;
  const sensitiveKeys = new Set(['api_token', 'api_starttime']);
  const questListPath = '/kcsapi/api_get_member/questlist';
  const questMutationPaths = new Set([
    '/kcsapi/api_req_quest/clearitemget',
    '/kcsapi/api_req_quest/stop',
    '/kcsapi/api_req_quest/start',
  ]);
  const questSnapshotCooldownMs = 15000;
  const binaryCaptureEnabled = __YAHAGI_BINARY_CAPTURE_ENABLED__;
  const utf8Encoder = binaryCaptureEnabled && typeof TextEncoder === 'function'
    ? new TextEncoder()
    : null;
  const nativeFetch = typeof window.fetch === 'function'
    ? window.fetch.bind(window)
    : null;
  let questSnapshotInFlight = false;
  let lastQuestSnapshotStartedAt = 0;
  let questMutationGeneration = 0;

  const targetPath = (value) => {
    try {
      const path = new URL(String(value), window.location.href).pathname;
      const targetPaths = window.__yahagiTargetPaths || newTargetPaths;
      return path.startsWith(targetPrefix) && targetPaths.has(path)
        ? path
        : null;
    } catch (_) {
      return null;
    }
  };

  const sanitizeValue = (value) => {
    if (Array.isArray(value)) return value.map(sanitizeValue);
    if (value !== null && typeof value === 'object') {
      const output = {};
      for (const [key, child] of Object.entries(value)) {
        if (!sensitiveKeys.has(key)) output[key] = sanitizeValue(child);
      }
      return output;
    }
    return value;
  };

  // URLSearchParams also accepts arbitrary text as a key. Keep opaque bodies
  // out of the bridge and quest pagination, including raw multipart sections.
  const formTextParams = (body) => {
    if (body.indexOf('=') < 1 ||
        body.includes(String.fromCharCode(10)) ||
        body.includes(String.fromCharCode(13))) return null;
    const params = new URLSearchParams(body);
    for (const key of params.keys()) {
      const name = key.endsWith('[]') ? key.slice(0, -2) : key;
      if (!name || /[^a-zA-Z0-9_.-]/.test(name)) return null;
    }
    return params;
  };

  const parseRequestParams = (body) => {
    const output = {};
    try {
      if (typeof body === 'string') {
        const params = formTextParams(body);
        if (params === null) return output;
        for (const [key, value] of params.entries()) {
          if (!sensitiveKeys.has(key)) output[key] = value;
        }
      } else if (
        typeof URLSearchParams !== 'undefined' &&
        body instanceof URLSearchParams
      ) {
        for (const [key, value] of body.entries()) {
          if (!sensitiveKeys.has(key)) output[key] = value;
        }
      }
    } catch (_) {}
    delete output.api_token;
    delete output.api_starttime;
    return sanitizeValue(output);
  };

  const publishStringFallback = (event) => {
    YahagiNativeCapture.postMessage(JSON.stringify(event));
  };

  const publish = (path, {
    method,
    requestBody,
    responseBody,
    statusCode,
    transport,
  }) => {
    try {
      if (path === null || typeof responseBody !== 'string') return;
      if (
        typeof YahagiNativeCapture !== 'object' ||
        typeof YahagiNativeCapture.postMessage !== 'function'
      ) return;

      if (questMutationPaths.has(path)) {
        const responseEnvelope = decodeKcsapiEnvelope(responseBody);
        if (
          responseEnvelope !== null &&
          Number(responseEnvelope.api_result) === 1
        ) {
          questMutationGeneration += 1;
        }
      }

      const event = {
        version: 1,
        kind: 'kcsapi_response',
        captureSessionId,
        captureDocumentId,
        captureDocumentStartedAtEpochMs,
        method: String(method || 'GET').toUpperCase(),
        path,
        requestParams: parseRequestParams(requestBody),
        responseBody,
        statusCode: Number.isInteger(statusCode) ? statusCode : 0,
        transport,
      };

      if (utf8Encoder !== null) {
        try {
          const { responseBody: body, ...metadata } = event;
          const metadataBytes = utf8Encoder.encode(JSON.stringify(metadata));
          const bodyBytes = utf8Encoder.encode(body);
          const payload = new ArrayBuffer(
            4 + metadataBytes.byteLength + bodyBytes.byteLength,
          );
          new DataView(payload).setUint32(0, metadataBytes.byteLength, false);
          new Uint8Array(payload, 4, metadataBytes.byteLength)
            .set(metadataBytes);
          new Uint8Array(payload, 4 + metadataBytes.byteLength)
            .set(bodyBytes);
          YahagiNativeCapture.postMessage(payload);
          return;
        } catch (_) {
          // Fall through to the string protocol for this individual event.
        }
      }
      publishStringFallback(event);
    } catch (_) {}
  };

  const requestBodyParams = (body) => {
    try {
      if (typeof body === 'string') return formTextParams(body);
      if (
        typeof URLSearchParams !== 'undefined' &&
        body instanceof URLSearchParams
      ) {
        return new URLSearchParams(body.toString());
      }
      if (typeof FormData !== 'undefined' && body instanceof FormData) {
        const params = new URLSearchParams();
        for (const [key, value] of body.entries()) {
          if (typeof value === 'string') params.append(key, value);
        }
        return params;
      }
    } catch (_) {}
    return null;
  };

  // Keep strings as-is. Copy mutable fields before dispatch, without reading streams.
  const snapshotRequestBody = (body) =>
    typeof body === 'string' ? body : requestBodyParams(body);

  const decodeKcsapiEnvelope = (body) => {
    if (typeof body !== 'string') return null;
    const json = body.startsWith('svdata=') ? body.slice(7) : body;
    try {
      const envelope = JSON.parse(json);
      return envelope && typeof envelope === 'object' ? envelope : null;
    } catch (_) {
      return null;
    }
  };

  const originalFetchResponse = (response) => {
    const originalResponses = window.__yahagiModOriginalResponses;
    return originalResponses ? originalResponses.fetch(response) : response;
  };

  const fetchQuestPage = async (url, baseParams, pageNo) => {
    if (nativeFetch === null) throw new Error('fetch unavailable');
    const params = new URLSearchParams(baseParams.toString());
    params.set('api_tab_id', '0');
    params.set('api_page_no', String(pageNo));
    const response = await nativeFetch(url, {
      method: 'POST',
      credentials: 'include',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
      },
      body: params.toString(),
    });
    if (!response.ok) throw new Error('quest snapshot request failed');
    const responseBody = await originalFetchResponse(response).text();
    const envelope = decodeKcsapiEnvelope(responseBody);
    if (
      !envelope ||
      Number(envelope.api_result) !== 1 ||
      !envelope.api_data ||
      typeof envelope.api_data !== 'object'
    ) {
      throw new Error('invalid quest snapshot response');
    }
    return { response, responseBody, envelope };
  };

  const syncCompleteQuestSnapshot = async (url, requestBody) => {
    const path = targetPath(url);
    const now = Date.now();
    if (
      path !== questListPath ||
      nativeFetch === null ||
      questSnapshotInFlight ||
      now - lastQuestSnapshotStartedAt < questSnapshotCooldownMs
    ) {
      return;
    }
    const baseParams = requestBodyParams(requestBody);
    if (baseParams === null || !baseParams.has('api_token')) return;

    const snapshotGeneration = questMutationGeneration;
    questSnapshotInFlight = true;
    lastQuestSnapshotStartedAt = now;
    try {
      const first = await fetchQuestPage(url, baseParams, 1);
      const firstData = first.envelope.api_data;
      const questCount = Math.max(0, Number(firstData.api_count) || 0);
      const declaredPageCount = Number(firstData.api_page_count) || 0;
      const firstList = Array.isArray(firstData.api_list) ? firstData.api_list : [];
      const firstIds = new Set(firstList.filter(
        (quest) => quest && typeof quest === 'object' && Number(quest.api_no) > 0,
      ).map((quest) => Number(quest.api_no)));
      const pageCount = declaredPageCount <= 1 && firstIds.size === questCount ? 1 : Math.max(
        1,
        Math.min(100, declaredPageCount || Math.ceil(questCount / 5)),
      );
      const pages = [first];
      for (let pageNo = 2; pageNo <= pageCount; pageNo += 1) {
        pages.push(await fetchQuestPage(url, baseParams, pageNo));
      }

      const availableById = new Map();
      for (const page of pages) {
        const list = Array.isArray(page.envelope.api_data.api_list)
          ? page.envelope.api_data.api_list
          : [];
        for (const quest of list) {
          if (
            quest &&
            typeof quest === 'object' &&
            Number(quest.api_no) > 0 &&
            Number(quest.api_state) >= 1 &&
            Number(quest.api_state) <= 3
          ) {
            availableById.set(Number(quest.api_no), quest);
          }
        }
      }

      const activeCount = Math.max(0, Number(firstData.api_exec_count) || 0);
      const activeQuests = Array.from(availableById.values()).filter(
        (quest) => Number(quest.api_state) >= 2,
      );
      if (availableById.size !== questCount || activeQuests.length !== activeCount) return;
      if (snapshotGeneration !== questMutationGeneration) return;
      const snapshotParams = new URLSearchParams(baseParams.toString());
      snapshotParams.set('api_tab_id', '0');
      snapshotParams.set('api_page_no', '1');
      snapshotParams.set('yahagi_full_quest_snapshot', '1');
      // The target set may have changed while fetching the snapshot pages.
      publish(targetPath(url), {
        method: 'POST',
        requestBody: snapshotParams,
        responseBody: JSON.stringify({
          api_result: 1,
          api_result_msg: 'OK',
          api_data: {
            ...firstData,
            api_count: availableById.size,
            api_list: Array.from(availableById.values()),
          },
        }),
        statusCode: first.response.status,
        transport: 'fetch',
      });
    } catch (_) {
      // Keep the previous cache when any page cannot be read or validated.
    } finally {
      questSnapshotInFlight = false;
    }
  };

  const captureResponse = (event) => {
    // Recheck the current list at completion. Only quest pages need a snapshot.
    const path = targetPath(event.url);
    publish(path, event);
    if (path === questListPath) {
      void syncCompleteQuestSnapshot(event.url, event.requestBody);
    }
  };

  if (typeof window.fetch === 'function') {
    const originalFetch = window.fetch;
    window.fetch = function(...args) {
      const input = args[0];
      const init = args[1];
      let url, method, requestBodyPromise;
      try {
        const isRequest = typeof Request !== 'undefined' && input instanceof Request;
        url = isRequest ? input.url : String(input);
        const path = targetPath(url);
        if (path !== null) {
          method = (init && init.method) || (isRequest ? input.method : 'GET');
          const requestBody = init ? init.body : null;
          if (requestBody !== null && requestBody !== undefined) {
            requestBodyPromise = Promise.resolve(snapshotRequestBody(requestBody));
          } else if (isRequest) {
            requestBodyPromise = Promise.resolve(null);
            const type = (input.headers.get('content-type') || '')
              .split(';', 1)[0].trim().toLowerCase();
            if (type === 'multipart/form-data') {
              // Do not decode file bytes or boundary text as URL parameters.
              requestBodyPromise = input.clone().formData()
                .then(requestBodyParams).catch(() => null);
            } else if (!type || type === 'application/x-www-form-urlencoded' ||
                       type === 'text/plain') {
              requestBodyPromise = input.clone().text().catch(() => null);
            }
          } else {
            requestBodyPromise = Promise.resolve(null);
          }
        }
      } catch (_) {
        // A consumed Request can throw on clone. Leave rejection to fetch.
      }

      return originalFetch.apply(this, args).then((response) => {
        if (requestBodyPromise) {
          try {
            const capturedResponse = originalFetchResponse(response);
            Promise.all([capturedResponse.clone().text(), requestBodyPromise])
              .then(([responseBody, capturedRequestBody]) => {
                captureResponse({
                  method,
                  url,
                  requestBody: capturedRequestBody,
                  responseBody,
                  statusCode: response.status,
                  transport: 'fetch',
                });
              })
              .catch(() => {});
          } catch (_) {
            // A mod's original response may be unavailable or already read.
          }
        }
        return response;
      });
    };
  }

  if (typeof XMLHttpRequest === 'function') {
    const originalOpen = XMLHttpRequest.prototype.open;
    const originalSend = XMLHttpRequest.prototype.send;
    const requests = new WeakMap();
    const detach = (xhr, request) => {
      if (!request || !request.finish) return;
      const finish = request.finish;
      request.finish = null;
      try {
        if (typeof xhr.removeEventListener === 'function') {
          xhr.removeEventListener('loadend', finish);
        }
      } catch (_) {}
    };

    XMLHttpRequest.prototype.open = function(method, url) {
      const previous = requests.get(this);
      // A game handler can reopen a completed request before our loadend.
      if (previous && previous.finish && this.readyState === 4) previous.finish();
      const request = { method, url: null, finish: null };
      // open fixes the URL even if the caller changes it before send.
      try { request.url = String(url); } catch (_) {}
      // OPENED can synchronously dispatch readystatechange and even send.
      requests.set(this, request);
      try {
        const result = originalOpen.apply(this, arguments);
        detach(this, previous);
        return result;
      } catch (error) {
        if (requests.get(this) === request) {
          detach(this, request);
          if (previous) requests.set(this, previous);
          else requests.delete(this);
        }
        throw error;
      }
    };

    XMLHttpRequest.prototype.send = function(body) {
      const request = requests.get(this);
      // A duplicate send must let the native method report InvalidStateError
      // without installing a second listener or disturbing the active one.
      if (!request || request.finish) return originalSend.apply(this, arguments);
      const path = targetPath(request.url);
      if (path !== null) {
        const requestBody = snapshotRequestBody(body);
        const finish = () => {
          if (requests.get(this) !== request || request.finish !== finish) return;
          // The previous request's loadend can follow a reentrant open/send.
          if (this.readyState > 0 && this.readyState < 4) return;
          detach(this, request);
          try {
            const originalResponses = window.__yahagiModOriginalResponses;
            let responseBody;
            if (this.responseType === '' || this.responseType === 'text') {
              responseBody = originalResponses
                ? originalResponses.xhrText(this) : this.responseText;
            } else if (this.responseType === 'json') {
              responseBody = JSON.stringify(originalResponses
                ? originalResponses.xhrJson(this) : this.response);
            }
            if (typeof responseBody === 'string') {
              const url = this.responseURL || request.url;
              captureResponse({
                method: request.method,
                url,
                requestBody,
                responseBody,
                statusCode: this.status,
                transport: 'xhr',
              });
            }
          } catch (_) {}
        };
        request.finish = finish;
        try {
          this.addEventListener('loadend', finish);
        } catch (_) {
          detach(this, request);
        }
      }
      try {
        return originalSend.apply(this, arguments);
      } catch (error) {
        detach(this, request);
        throw error;
      }
    };
  }
})();
''';
}

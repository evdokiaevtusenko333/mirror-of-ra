function decrypt(hex) {
    try {
        const seed = parseInt(hex.substring(0, 4), 16);
        const rest = hex.substring(4);
        const count = Math.floor(rest.length / 6);

        const idx = [];
        for (let i = 0; i < count; i++) {
            idx.push(parseInt(rest.substring(i * 4, i * 4 + 4), 16));
        }

        const dataStart = 4 * count;
        const data = [];
        for (let i = 0; i < count; i++) {
            data.push(
                parseInt(rest.substring(dataStart + i * 2, dataStart + i * 2 + 2), 16),
            );
        }

        const shut = new Array(count);
        for (let i = 0; i < count; i++) {
            shut[i] = data[idx[i]];
        }

        const orig = new Array(count);
        for (let i = 0; i < count; i++) {
            const b = (shut[i] - ((i + seed) & 0xff) + 256) & 0xff;
            orig[i] = b ^ ((seed + ((i * i) & 0xffff)) & 0xff);
        }

        return new TextDecoder().decode(Uint8Array.from(orig));
    } catch (e) {
        console.log("Decrypt error:", e);
        return "";
    }
}

function encrypt(jsonStr) {
    const bytes = new TextEncoder().encode(jsonStr);
    const count = bytes.length;
    const seed = Math.floor(Math.random() * 0xffff);

    const idx = [...Array(count).keys()];
    for (let i = count - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [idx[i], idx[j]] = [idx[j], idx[i]];
    }

    const shut = new Array(count);
    for (let i = 0; i < count; i++) {
        const b = bytes[i] ^ ((seed + ((i * i) & 0xffff)) & 0xff);
        shut[i] = (b + ((i + seed) & 0xff)) & 0xff;
    }

    const data = new Array(count);
    for (let i = 0; i < count; i++) {
        data[idx[i]] = shut[i];
    }

    let result = seed.toString(16).padStart(4, "0");
    for (let i = 0; i < count; i++) {
        result += idx[i].toString(16).padStart(4, "0");
    }
    for (let i = 0; i < count; i++) {
        result += data[i].toString(16).padStart(2, "0");
    }

    return result;
}

// aes и блоб, как ждет апка
const AES_KEY_STR = "1234567890ABCDEF";
const AES_IV_STR = "ABCDEF1234567890";

async function aesDecrypt(buffer) {
    const enc = new TextEncoder();

    const key = await crypto.subtle.importKey(
        "raw",
        enc.encode(AES_KEY_STR),
        { name: "AES-CBC" },
        false,
        ["decrypt"],
    );

    const result = await crypto.subtle.decrypt(
        { name: "AES-CBC", iv: enc.encode(AES_IV_STR) },
        key,
        buffer,
    );

    return new Uint8Array(result);
}

function unpackBlob(arr) {
    if (arr.length < 5) throw new Error("BLOB too short");
    if (arr[0] !== 0xAB || arr[1] !== 0xCD) {
        throw new Error("Invalid BLOB");
    }

    const len = (arr[2] << 8) | arr[3];
    const salt = arr[4];

    if (arr.length < 5 + len) {
        throw new Error("Bad BLOB len");
    }

    const out = new Uint8Array(len);
    for (let i = 0; i < len; i++) {
        out[i] = arr[5 + i] ^ salt;
    }

    return new TextDecoder().decode(out);
}

// wire keys
const OP = {
    deviceSync: "M0",
    tokenRefresh: "M1",
    telemetry: "M2",
    engagement: "M3",
};

const K = {
    appId: "x9a",
    uid: "x9b",
    deviceId: "x9c",
    adId: "x9d",
    pushToken: "x9e",
    referer: "x9f",
    refererStatus: "r5",
    oneLink: "x9g",
    naming: "x9h",
    userAgent: "x9i",
    deviceModel: "x9j",
    androidId: "x9k",
    appVersion: "x9l",
    deviceTimeMs: "x9m",
    deviceTimeIso: "x9n",
    deviceTimezoneOffsetMinutes: "x9o",
    sessionRef: "x9p",
    logEvent: "t0a",
    logTimeMs: "t0b",
    pushLabel: "t0c",
    pushBase: "t0d",
    logSource: "t0e",
    logValueA: "t0f",
    logValueB: "t0g",
    logSendId: "t0h",
};

const R = {
    launchA: "y0a",
    launchB: "y0b",
    launchC: "y0c",
    launchD: "y0d",
    launchE: "y0e",
    launchF: "y0f",
    launchG: "y0g",
    phase: "y0h",
    routeLocal: "y0i",
    holdForToken: "y0j",
    holdForDelivery: "y0k",
    detail: "y0l",
    retryMs: "y0m",
    deliveryKind: "y0t",
};

const K2N = {
    [K.appId]: "appId",
    [K.uid]: "uid",
    [K.deviceId]: "deviceID",
    [K.adId]: "adId",
    [K.pushToken]: "pushToken",
    [K.referer]: "referer",
    [K.refererStatus]: "refererStatus",
    [K.oneLink]: "oneLink",
    [K.naming]: "naming",
    [K.userAgent]: "userAgent",
    [K.deviceModel]: "deviceModel",
    [K.androidId]: "androidId",
    [K.appVersion]: "app_version",
    [K.deviceTimeMs]: "deviceTimeMs",
    [K.deviceTimeIso]: "deviceTimeIso",
    [K.deviceTimezoneOffsetMinutes]: "deviceTimezoneOffsetMinutes",
    [K.sessionRef]: "bootstrapRequestId",
    [K.logEvent]: "logEvent",
    [K.logTimeMs]: "logTimeMs",
    [K.pushLabel]: "pushLabel",
    [K.pushBase]: "pushBase",
    [K.logSource]: "logSource",
    [K.logValueA]: "logValueA",
    [K.logValueB]: "logValueB",
    [K.logSendId]: "sendid",
};

function decodeVars(variables) {
    const raw = variables && typeof variables === "object" ? variables : {};
    const out = {};

    for (const [wireKey, canonical] of Object.entries(K2N)) {
        if (raw[wireKey] === undefined || raw[wireKey] === null) {
            continue;
        }

        if (canonical === "naming" && typeof raw[wireKey] === "string") {
            try {
                out[canonical] = JSON.parse(raw[wireKey]);
            } catch {
                out[canonical] = raw[wireKey];
            }
        } else {
            out[canonical] = raw[wireKey];
        }
    }

    const pushTokenRecovery = recoverPushToken(raw, out);
    if (pushTokenRecovery.value) {
        out.pushToken = pushTokenRecovery.value;
    } else {
        out.pushToken = "";
    }

    const finalPushToken = cleanStateText(out.pushToken, 4096);
    const finalReferer = cleanStateText(out.referer, 4096);
    Object.defineProperty(out, "__diagnostics", {
        enumerable: false,
        value: {
            payloadSchema: "v0",
            rawFieldCount: Object.keys(raw).length,
            mappedFieldCount: Object.keys(out).length,
            pushToken: finalPushToken ? "present" : "empty",
            pushTokenSource: pushTokenRecovery.source,
            pushTokenRecovered: pushTokenRecovery.recovered === true,
            pushTokenLooksValid: isLikelyFcmToken(finalPushToken) ? "true" : "false",
            orderedPushTokenLooksValid:
                pushTokenRecovery.orderedLooksValid === true ? "true" : "false",
            pushTokenChars: finalPushToken.length,
            referer: finalReferer ? "present" : "empty",
            refererChars: finalReferer.length,
            refererStatus: cleanStateText(out.refererStatus, 128),
        },
    });

    return out;
}

function recoverPushToken(rawPayload, mappedPayload) {
    const mapped = cleanStateText(mappedPayload?.pushToken, 4096);
    const mappedLooksValid = isLikelyFcmToken(mapped);
    if (mapped && mappedLooksValid) {
        return {
            value: mapped,
            source: "ordered_field",
            recovered: false,
            orderedLooksValid: true,
        };
    }

    for (const key of [
        K.pushToken,
        "pushToken",
        "push_token",
        "fcmToken",
        "fcm_token",
        "firebaseToken",
        "firebase_token",
        "registrationToken",
        "registration_token",
    ]) {
        const value = cleanStateText(rawPayload?.[key], 4096);
        if (isLikelyFcmToken(value)) {
            return {
                value,
                source: `named_field:${key}`,
                recovered: true,
                orderedLooksValid: mappedLooksValid,
            };
        }
    }

    for (const [key, value] of Object.entries(rawPayload || {})) {
        const token = cleanStateText(value, 4096);
        if (isLikelyFcmToken(token)) {
            return {
                value: token,
                source: mapped
                    ? `heuristic_over_suspicious_ordered:${key}`
                    : `heuristic:${key}`,
                recovered: true,
                orderedLooksValid: mappedLooksValid,
            };
        }
    }

    if (mapped) {
        return {
            value: "",
            source: "invalid_ordered_field",
            recovered: false,
            orderedLooksValid: false,
        };
    }

    return {
        value: "",
        source: "empty",
        recovered: false,
        orderedLooksValid: false,
    };
}

function isLikelyFcmToken(value) {
    const token = String(value || "").trim();
    if (token.length < 80 || token.length > 4096) return false;
    if (!token.includes(":")) return false;
    if (/[\s=&/?#{}[\]"']/.test(token)) return false;
    return /^[A-Za-z0-9_:\-.]+$/.test(token);
}

// отсеиваем мусор
function isGoogleProvider(req) {
    const asOrg =
        req.cf?.asOrganization ||
        req.headers.get("x-as-organization") ||
        "";
    const asn = String(req.cf?.asn || req.headers.get("x-asn") || "");

    if (asn === "15169") return true;
    if (!asOrg) return false;

    return asOrg.toLowerCase().includes("google");
}

function isEmulatorUA(ua) {
    if (!ua) return true;

    const u = ua.toLowerCase();
    return (
        u.includes("sdk_gphone") ||
        u.includes("emulator") ||
        u.includes("generic") ||
        u.includes("google_sdk") ||
        u.includes("headless") ||
        u.includes("bot") ||
        u.includes("crawl")
    );
}

const UNSUPPORTED_DEVICES = new Set([
    "huawei hry-lx1t",
    "oneplus oneplus8pro",
]);

function normalizeDeviceModel(value) {
    return String(value || "")
        .replace(/\s+/g, " ")
        .trim()
        .toLowerCase();
}

function isUnsupportedDeviceModel(payload) {
    const model = normalizeDeviceModel(
        payload?.deviceModel ||
        payload?.device_model ||
        payload?.model ||
        payload?.device,
    );
    if (model && UNSUPPORTED_DEVICES.has(model)) {
        return true;
    }

    const ua = normalizeDeviceModel(payload?.userAgent || payload?.user_agent);
    return Array.from(UNSUPPORTED_DEVICES).some((device) => ua.includes(device));
}

// мелкие хелперы
function cleanResponseText(text) {
    return text
        .trim()
        .replace(/^"+|"+$/g, "")
        .replace(/^'+|'+$/g, "")
        .replace(/\\/g, "");
}

function extractUpstreamUrl(textResponse) {
    const cleaned = cleanResponseText(textResponse);
    if (!cleaned) {
        return "";
    }

    if (cleaned.startsWith("http")) {
        return cleaned;
    }

    try {
        const parsed = JSON.parse(cleaned);
        if (typeof parsed === "string" && parsed.trim().startsWith("http")) {
            return cleanResponseText(parsed);
        }
        if (parsed && typeof parsed === "object") {
            for (const key of [
                "url",
                "link",
                "finalUrl",
                "final_url",
                "redirectUrl",
                "redirect_url",
                "redirectUrlInitial",
                "redirect_url_initial",
            ]) {
                const candidate = cleanResponseText(parsed[key]);
                if (candidate.startsWith("http")) {
                    return candidate;
                }
            }
        }
    } catch {
        // plain text, not json
    }

    const match = cleaned.match(/https?:\/\/[^\s"'<>]+/i);
    return match ? cleanResponseText(match[0]) : "";
}

function toHeaderSafeAscii(value) {
    return String(value || "")
        .replace(/[^\x20-\x7E]/g, "")
        .trim();
}

function getClientIp(request) {
    const cfIp = request.headers.get("cf-connecting-ip");
    if (cfIp) return cfIp.trim();

    const forwardedFor = request.headers.get("x-forwarded-for");
    if (forwardedFor) {
        return forwardedFor.split(",")[0].trim();
    }

    return request.headers.get("x-real-ip") || "unknown";
}

function jsonResponse(body, status = 200) {
    return new Response(JSON.stringify(body), {
        status,
        headers: {
            "content-type": "application/json; charset=utf-8",
            "access-control-allow-origin": "*",
        },
    });
}

function sid(payload) {
    return cleanStateText(payload?.bootstrapRequestId, 256);
}

function okResp(phase = "ok") {
    return jsonResponse({
        [R.phase]: cleanStateText(phase, 64) || "ok",
    });
}

function blockResp(payload, reason) {
    return jsonResponse({
        [R.routeLocal]: "true",
        [R.detail]: cleanStateText(reason, 256) || "blocked",
        [K.sessionRef]: sid(payload),
    });
}

function gameResp(env, payload, reason, extra = {}) {
    const gameConfig = normalizeGameConfig({
        ...resolveGameConfig(env),
        ...extra,
    });
    return jsonResponse({
        [R.routeLocal]: "true",
        [R.detail]: cleanStateText(reason, 256) || "g0",
        [K.sessionRef]: sid(payload),
        gameConfig: JSON.stringify(gameConfig),
        ...gameConfig,
    });
}

function waitResp(payload, extra = {}) {
    const body = {
        [R.phase]: cleanStateText(extra.phase, 64) || "q1",
        [K.sessionRef]: sid(payload),
    };

    if (extra.holdForToken) {
        body[R.holdForToken] = "true";
    }
    if (extra.holdForDelivery !== false) {
        body[R.holdForDelivery] = "true";
    }

    const detail = cleanStateText(extra.reason, 256);
    if (detail) {
        body[R.detail] = detail;
    }

    const retryMs = Number.parseInt(String(extra.retryMs ?? ""), 10);
    if (Number.isFinite(retryMs) && retryMs > 0) {
        body[R.retryMs] = String(Math.min(retryMs, 15000));
    }

    return jsonResponse(body);
}

function webResp(payload, launchUrl, reason = "") {
    const url = cleanStateText(launchUrl, 4096);
    if (!url.startsWith("http")) {
        return blockResp(payload, reason || "invalid_web_url");
    }

    const body = {
        [R.launchA]: url,
        [R.phase]: "web",
        [K.sessionRef]: sid(payload),
    };
    const detail = cleanStateText(reason, 256);
    if (detail) {
        body[R.detail] = detail;
    }
    return jsonResponse(body);
}

async function parseReq(request) {
    const contentType = request.headers.get("content-type") || "";
    if (!contentType.includes("application/json")) {
        return { ok: false, error: "expected_json" };
    }

    let body;
    try {
        body = await request.json();
    } catch {
        return { ok: false, error: "bad_json" };
    }

    if (body?.kind !== "mutation") {
        return { ok: false, error: "expected_mutation" };
    }

    const operationKey = cleanStateText(body.key, 16);
    if (!operationKey) {
        return { ok: false, error: "missing_operation_key" };
    }

    return {
        ok: true,
        operationKey,
        variables: body.variables && typeof body.variables === "object"
            ? body.variables
            : {},
    };
}

function connectResponse(payload, status = 200) {
    return new Response(encodeProtoStringField(1, payload), {
        status,
        headers: {
            "content-type": "application/proto",
            "connect-protocol-version": "1",
            "access-control-allow-origin": "*",
        },
    });
}

function connectError(code, message, status = 400) {
    return new Response(JSON.stringify({ code, message }), {
        status,
        headers: {
            "content-type": "application/json",
            "access-control-allow-origin": "*",
        },
    });
}

function encodeVarint(value) {
    const out = [];
    let next = value;
    while (next >= 0x80) {
        out.push((next & 0x7f) | 0x80);
        next >>>= 7;
    }
    out.push(next);
    return out;
}

function readVarint(bytes, offset) {
    let result = 0;
    let shift = 0;
    let nextOffset = offset;

    while (nextOffset < bytes.length) {
        const byte = bytes[nextOffset++];
        result |= (byte & 0x7f) << shift;
        if ((byte & 0x80) === 0) {
            return { value: result, offset: nextOffset };
        }
        shift += 7;
        if (shift > 63) {
            throw new Error("Bad protobuf varint");
        }
    }

    throw new Error("Unexpected protobuf EOF");
}

function skipProtoField(bytes, offset, wireType) {
    switch (wireType) {
        case 0:
            return readVarint(bytes, offset).offset;
        case 1:
            return offset + 8;
        case 2: {
            const len = readVarint(bytes, offset);
            return len.offset + len.value;
        }
        case 5:
            return offset + 4;
        default:
            throw new Error(`Unsupported protobuf wire type: ${wireType}`);
    }
}

function readProtoBytesField(bytes, wantedFieldNumber) {
    let offset = 0;
    while (offset < bytes.length) {
        const key = readVarint(bytes, offset);
        offset = key.offset;

        const fieldNumber = key.value >> 3;
        const wireType = key.value & 0x07;
        if (wireType !== 2) {
            offset = skipProtoField(bytes, offset, wireType);
            continue;
        }

        const len = readVarint(bytes, offset);
        offset = len.offset;
        const end = offset + len.value;
        if (end > bytes.length) {
            throw new Error("Bad protobuf length");
        }

        if (fieldNumber === wantedFieldNumber) {
            return bytes.slice(offset, end);
        }
        offset = end;
    }
    return null;
}

function encodeProtoStringField(fieldNumber, value) {
    const data = new TextEncoder().encode(value);
    return Uint8Array.from([
        ...encodeVarint((fieldNumber << 3) | 2),
        ...encodeVarint(data.length),
        ...data,
    ]);
}

async function readConnectPayload(request) {
    const body = new Uint8Array(await request.arrayBuffer());
    const payload = readProtoBytesField(body, 1);
    if (!payload) {
        return null;
    }
    return payload.buffer.slice(
        payload.byteOffset,
        payload.byteOffset + payload.byteLength,
    );
}
const DEFAULT_STATE_API_URL =
    "https://block-users-sql.oleksandr-android-dev.workers.dev/state";

function cleanStateText(value, maxLen = 2048) {
    return String(value || "")
        .replace(/[\u0000-\u001f\u007f]/g, "")
        .trim()
        .slice(0, maxLen);
}

function cleanStateId(value) {
    return cleanStateText(value, 160).replace(/[^a-zA-Z0-9._:-]/g, "");
}

function setLogGate(env) {
    const raw = cleanStateText(env?.CFG_C || "", 16)
        .toLowerCase();
    globalThis.__logGate = raw === "true" || raw === "1" || raw === "yes";
}

function logMain(event, data = {}) {
    if (globalThis.__logGate !== true) {
        return;
    }
    console.log(`[WORKER][${event}]`, JSON.stringify(data));
}

function previewText(value, maxLen = 240) {
    const text = String(value || "").replace(/\s+/g, " ").trim();
    return text.length > maxLen ? `${text.slice(0, maxLen)}...` : text;
}

function previewUrl(value) {
    const raw = String(value || "").trim();
    if (!raw) return "";

    let url = raw;
    try {
        const parsed = new URL(raw);
        if (parsed.searchParams.has("push")) {
            parsed.searchParams.set("push", "present");
        }
        url = parsed.toString();
    } catch {
        url = raw.replace(/([?&]push=)[^&#]*/i, "$1present");
    }

    return url.length > 180 ? `${url.slice(0, 180)}...` : url;
}

function previewStateResponseText(text) {
    try {
        const parsed = JSON.parse(String(text || ""));
        if (parsed && typeof parsed === "object") {
            if (parsed.pushToken) parsed.pushToken = "present";
            if (parsed.push_token) parsed.push_token = "present";
            if (parsed.fcmToken) parsed.fcmToken = "present";
            if (parsed.fcm_token) parsed.fcm_token = "present";
            if (parsed.finalUrl) parsed.finalUrl = previewUrl(parsed.finalUrl);
            if (parsed.final_url) parsed.final_url = previewUrl(parsed.final_url);
            return previewText(JSON.stringify(parsed));
        }
    } catch {
        // non-json body
    }

    return previewText(text);
}

function stateLogPayload(body) {
    return {
        op: body?.op || "",
        appId: body?.appId || "",
        uid: body?.uid || body?.userUid || body?.user_uid ? "present" : "empty",
        androidId: body?.androidId ? "present" : "empty",
        adId: body?.adId ? "present" : "empty",
        deviceModel: body?.deviceModel || "",
        userAgent: body?.userAgent ? `present len=${String(body.userAgent).length}` : "empty",
        ip: body?.ip || "",
        app_version: body?.app_version || "",
        reason: body?.reason || "",
        finalUrl: previewUrl(body?.finalUrl || body?.final_url),
        pushToken: body?.pushToken || body?.push_token ? "present" : "empty",
    };
}

function stateLogResponse(data) {
    return {
        ok: data?.ok === true,
        found: data?.found === true,
        blocked: data?.blocked === true || data?.user_block === true,
        reason: data?.reason || "",
        hasFinalUrl: Boolean(data?.finalUrl || data?.final_url),
        finalUrl: previewUrl(data?.finalUrl || data?.final_url),
        hasPushToken: Boolean(
            data?.pushToken ||
            data?.push_token ||
            data?.fcmToken ||
            data?.fcm_token,
        ),
        app_version: data?.app_version || "",
    };
}

function payloadIdentityLog(payload) {
    return {
        operationKey: cleanStateText(payload?.__operationKey, 16),
        appId: payload?.appId || "",
        uid: payload?.uid || payload?.userUid || payload?.user_uid ? "present" : "empty",
        androidId: payload?.androidId ? "present" : "empty",
        adId: payload?.adId ? "present" : "empty",
        deviceModel: payload?.deviceModel || "",
        userAgent: payload?.userAgent ? `present len=${String(payload.userAgent).length}` : "empty",
        app_version: payload?.app_version || payload?.appVersion || "",
        ip: payload?.ip || "",
        pushToken: payload?.pushToken ? "present" : "empty",
        pushTokenLooksValid: isLikelyFcmToken(payload?.pushToken) ? "true" : "false",
        referer: payload?.referer ? "present" : "empty",
        refererChars: String(payload?.referer || "").length,
        refererStatus: cleanStateText(payload?.refererStatus, 128),
        sessionRef: cleanStateText(payload?.bootstrapRequestId, 256),
    };
}

function resolveStateApiUrl(env) {
    const raw = cleanStateText(env?.STATE_API_URL || DEFAULT_STATE_API_URL, 2048);
    if (!raw) return "";

    try {
        const url = new URL(raw);
        if (!url.pathname || url.pathname === "/") {
            url.pathname = "/state";
        } else if (!url.pathname.endsWith("/state")) {
            url.pathname = `${url.pathname.replace(/\/+$/g, "")}/state`;
        }
        url.search = "";
        url.hash = "";
        return url.toString();
    } catch (e) {
        console.log("State API URL invalid:", e);
        return "";
    }
}

async function stateRequest(env, body) {
    const endpoint = resolveStateApiUrl(env);
    if (!endpoint) {
        logMain("DB_SKIP", { reason: "empty_state_api_url", request: stateLogPayload(body) });
        return null;
    }

    const token = cleanStateText(env?.STATE_API_TOKEN || "", 512);
    const headers = {
        "content-type": "application/json",
    };
    if (token) {
        headers["x-state-token"] = token;
    }

    try {
        logMain("DB_REQUEST", {
            endpoint,
            request: stateLogPayload(body),
        });
        const response = await fetch(endpoint, {
            method: "POST",
            headers,
            body: JSON.stringify(body),
        });
        const text = await response.text();
        logMain("DB_RESPONSE_RAW", {
            status: response.status,
            body: previewStateResponseText(text),
        });
        if (!response.ok) {
            logMain("DB_HTTP_FAIL", {
                status: response.status,
                body: previewStateResponseText(text),
                request: stateLogPayload(body),
            });
            return null;
        }

        const data = JSON.parse(text);
        if (data?.ok !== true) {
            logMain("DB_REJECTED", {
                response: stateLogResponse(data),
                raw: previewText(text),
            });
            return null;
        }
        logMain("DB_RESPONSE", {
            requestOp: body?.op || "",
            response: stateLogResponse(data),
        });
        return data;
    } catch (e) {
        logMain("DB_ERROR", {
            request: stateLogPayload(body),
            error: String(e?.message || e),
        });
        return null;
    }
}

function assertStateToken(request, env) {
    const expected = cleanStateText(env?.STATE_API_TOKEN || "", 512);
    if (!expected) return true;
    return request.headers.get("x-state-token") === expected;
}

async function handleStateRequest(request, env) {
    if (request.method !== "POST") {
        return jsonResponse({ ok: false, error: "expected_post" }, 405);
    }

    if (!assertStateToken(request, env)) {
        return jsonResponse({ ok: false, error: "forbidden" }, 403);
    }

    let body;
    try {
        body = await request.json();
    } catch {
        return jsonResponse({ ok: false, error: "bad_json" }, 400);
    }

    const remote = await stateRequest(env, body);
    if (remote) {
        return jsonResponse(remote);
    }
    return jsonResponse({ ok: false, error: "state_api_unavailable" }, 503);
}

function stateIdentity(payload) {
    const appId = cleanStateId(payload?.appId);
    const uid = cleanStateText(payload?.uid || payload?.userUid || payload?.user_uid, 256);
    const adId = cleanStateText(payload?.adId || payload?.ad_id, 256);
    const userAgent = cleanStateText(payload?.userAgent || payload?.user_agent, 2048);
    const androidId = cleanStateText(payload?.androidId || payload?.android_id, 256);
    const ip = cleanStateText(payload?.ip, 128);
    const appVersion = cleanStateText(payload?.app_version || payload?.appVersion, 128);
    if (!appId || (!uid && !androidId && !adId)) {
        console.log(
            "State identity missing:",
            "appId=",
            appId || "empty",
            "uid=",
            uid ? "present" : "empty",
            "androidId=",
            androidId ? "present" : "empty",
            "adId=",
            adId ? "present" : "empty",
        );
        return null;
    }
    return { appId, uid, adId, userAgent, androidId, ip, app_version: appVersion };
}

async function getUserState(env, payload) {
    const identity = stateIdentity(payload);
    if (!identity) {
        console.log("State API get skipped: no identity");
        return null;
    }
    return stateRequest(env, {
        op: "get",
        ...identity,
    });
}

async function saveFinalUrlState(env, payload, finalUrl) {
    const identity = stateIdentity(payload);
    if (!identity) {
        console.log("State API set_final_url skipped: no identity");
        return null;
    }
    return await stateRequest(env, {
        op: "set_final_url",
        ...identity,
        finalUrl,
    });
}

async function savePushTokenState(env, payload, pushToken) {
    const identity = stateIdentity(payload);
    if (!identity) {
        console.log("State API set_push_token skipped: no identity");
        return null;
    }

    const cleanToken = cleanStateText(pushToken, 4096);
    if (!cleanToken) {
        logMain("DB_PUSH_TOKEN_SKIP", { reason: "empty_push_token" });
        return null;
    }

    return await stateRequest(env, {
        op: "set_push_token",
        ...identity,
        pushToken: cleanToken,
    });
}

function finalUrlFromState(state) {
    return cleanResponseText(state?.finalUrl || state?.final_url || "");
}

function pushTokenFromState(state) {
    return cleanStateText(
        state?.pushToken ||
        state?.push_token ||
        state?.fcmToken ||
        state?.fcm_token ||
        state?.firebaseToken ||
        state?.firebase_token ||
        "",
        4096,
    );
}

function hydratePushTokenFromState(payload, state) {
    if (cleanStateText(payload?.pushToken, 4096)) {
        return false;
    }

    const storedPushToken = pushTokenFromState(state);
    if (!storedPushToken || !isLikelyFcmToken(storedPushToken)) {
        return false;
    }

    payload.pushToken = storedPushToken;
    logMain("DB_PUSH_TOKEN_HYDRATED", {
        identity: payloadIdentityLog(payload),
        pushTokenChars: String(storedPushToken.length),
    });
    return true;
}

function isPushTokenUpdateEvent(payload, operationKey = "") {
    if (operationKey === OP.tokenRefresh) {
        return true;
    }
    return cleanStateText(payload?.eventType, 128) === "push_token_update";
}

function withPushTokenParam(finalUrl, pushToken) {
    const cleanUrl = cleanResponseText(finalUrl);
    const cleanToken = cleanStateText(pushToken, 4096);
    if (!cleanUrl || !cleanToken) return cleanUrl;

    try {
        const parsed = new URL(cleanUrl);
        parsed.searchParams.set("push", cleanToken);
        return parsed.toString();
    } catch {
        const separator = cleanUrl.includes("?") ? "&" : "?";
        return `${cleanUrl}${separator}push=${encodeURIComponent(cleanToken)}`;
    }
}

function delayMsFromEnv(raw, fallback, max = 30000) {
    const parsed = Number.parseInt(String(raw ?? ""), 10);
    if (!Number.isFinite(parsed)) return fallback;
    return Math.min(max, Math.max(0, parsed));
}

async function readFinalUrlFromDbAfterSave(env, payload, fallbackUrl, savedState) {
    const delayMs = delayMsFromEnv(env?.DB_AFTER_SAVE_DELAY_MS, 700, 10000);
    const fallback = cleanResponseText(fallbackUrl);

    if (delayMs > 0) {
        logMain("DB_AFTER_SAVE_DELAY", {
            delayMs: String(delayMs),
            fallbackUrl: previewUrl(fallback),
            saved: savedState?.ok === true,
        });
        await sleep(delayMs);
    }

    const storedState = await getUserState(env, payload);
    const dbFinalUrl = finalUrlFromState(storedState);
    if (dbFinalUrl.startsWith("http")) {
        logMain("DB_AFTER_SAVE_HIT", {
            finalUrl: previewUrl(dbFinalUrl),
            saved: savedState?.ok === true,
            db: stateLogResponse(storedState),
        });
        return {
            finalUrl: dbFinalUrl,
            storedState,
            linkSource: "db_after_save",
            stateChecked: "true",
            stateSaved: savedState?.ok === true ? "true" : "false",
        };
    }

    logMain("DB_AFTER_SAVE_MISS", {
        fallbackUrl: previewUrl(fallback),
        saved: savedState?.ok === true,
        db: stateLogResponse(storedState),
    });
    return {
        finalUrl: fallback,
        storedState,
        linkSource: "forker_after_db_miss",
        stateChecked: "true",
        stateSaved: savedState?.ok === true ? "true" : "false",
    };
}

async function blockUserState(env, payload, reason) {
    const identity = stateIdentity(payload);
    if (!identity) {
        console.log("State API block skipped: no identity reason=", reason);
        return;
    }
    await stateRequest(env, {
        op: "block",
        ...identity,
        reason,
    });
}

function appendSendId(url, sendId) {
    const cleanUrl = String(url || "").trim();
    const cleanSendId = String(sendId || "").trim();
    if (!cleanUrl || !cleanSendId) return cleanUrl;

    try {
        const parsed = new URL(cleanUrl);
        parsed.searchParams.append("sub_id_2", cleanSendId);
        return parsed.toString();
    } catch {
        const separator = cleanUrl.includes("?") ? "&" : "?";
        return `${cleanUrl}${separator}sub_id_2=${encodeURIComponent(cleanSendId)}`;
    }
}

function cachedStateResult(payload, finalUrl, touchState, linkSource = "db") {
    const stateSaved = touchState?.ok === true ? "true" : "false";
    return {
        redirectUrl: "",
        redirectUrlInitial: cleanResponseText(finalUrl),
        savedLink: "hit",
        linkSource,
        stateChecked: "true",
        stateSaved,
    };
}

function futureDeviceTimeResult(env, payload, guard) {
    return gameConfigResult(env, "future_device_time", {
        serverTimeMs: String(guard.serverTimeMs),
        deviceTimeMs: String(guard.deviceTimeMs),
        timeGuardReason: "future_device_time",
    });
}

function checkFutureDeviceTime(env, payload) {
    const raw = String(payload?.deviceTimeMs || "").trim();
    if (!raw) return null;

    const deviceTimeMs = Number.parseInt(raw, 10);
    if (!Number.isFinite(deviceTimeMs)) return null;

    const serverTimeMs = Date.now();
    const graceSeconds = boundedInt(
        env?.DEVICE_FUTURE_TIME_GRACE_SECONDS || "300",
        0,
        86400,
        300,
    );
    const graceMs = Number.parseInt(graceSeconds, 10) * 1000;
    if (deviceTimeMs > serverTimeMs + graceMs) {
        return { deviceTimeMs, serverTimeMs, graceMs };
    }

    return null;
}

const DEFAULT_FORKER_URL = "https://banda-track-api.space/api/click-trusted";
const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const DEFAULT_GAME_CONFIG = {
    goalScore: "100",
    startTime: "45",
    maxHits: "3",
    bonusDuration: "5",
    speedRampInterval: "10",
    speedRampFactor: "1.12",
    baseFallSpeed: "0.45",
    baseSpawnInterval: "0.85",
    dogDrift: "0.018",
    fishToWin: "5",
    targetFish: "5",
    mode: "default",
    pinStartLives: "5",
    pinMaxLives: "5",
    pinMaxLevel: "8",
    pinSafeBase: "3",
    pinSafeMax: "6",
    pinSafeScore: "100",
    pinBonusScore: "250",
    pinBallSpeedMultiplier: "1",
    pinGravityMultiplier: "1",
    serverTimeMs: "",
    deviceTimeMs: "",
    timeGuardReason: "",
};
let cachedFcmAccessToken = "";
let cachedFcmAccessTokenExpiresAtMs = 0;

function gameConfigResult(env, reason, extra = {}) {
    const gameConfig = normalizeGameConfig({
        ...resolveGameConfig(env),
        ...extra,
    });
    return {
        redirectUrl: "",
        redirectUrlInitial: "",
        reason: cleanStateText(reason, 256),
        gameConfig: JSON.stringify(gameConfig),
        ...gameConfig,
    };
}

function resolveGameConfig(env) {
    const raw = cleanStateText(env?.GAME_CONFIG_JSON, 4096);
    if (raw) {
        try {
            return normalizeGameConfig(JSON.parse(raw));
        } catch (e) {
            logMain("GAME_CONFIG_JSON_INVALID", { error: String(e?.message || e) });
        }
    }

    return normalizeGameConfig(DEFAULT_GAME_CONFIG);
}

function normalizeGameConfig(input) {
    const cfg = { ...DEFAULT_GAME_CONFIG, ...(input || {}) };
    const fishToWin = boundedInt(
        cfg.fishToWin ??
        cfg.fish_to_win ??
        cfg.targetFish ??
        cfg.target_fish ??
        cfg.pinStartLives ??
        cfg.pin_start_lives,
        1,
        9,
        5,
    );
    const mode = cleanStateText(
        cfg.mode ?? cfg.gameMode ?? cfg.game_mode ?? DEFAULT_GAME_CONFIG.mode,
        32,
    ) || DEFAULT_GAME_CONFIG.mode;
    const pinMaxLives = boundedInt(
        cfg.pinMaxLives ?? cfg.pin_max_lives ?? fishToWin,
        1,
        9,
        Number.parseInt(fishToWin, 10) || 5,
    );
    const pinMaxLevel = boundedInt(cfg.pinMaxLevel ?? cfg.pin_max_level, 1, 32, 8);
    const pinSafeBase = boundedInt(cfg.pinSafeBase ?? cfg.pin_safe_base, 1, 12, 3);
    const pinSafeMax = boundedInt(cfg.pinSafeMax ?? cfg.pin_safe_max, 1, 16, 6);
    const pinSafeScore = boundedInt(cfg.pinSafeScore ?? cfg.pin_safe_score, 1, 99999, 100);
    const pinBonusScore = boundedInt(cfg.pinBonusScore ?? cfg.pin_bonus_score, 1, 99999, 250);
    const pinBallSpeedMultiplier = boundedNumber(
        cfg.pinBallSpeedMultiplier ?? cfg.pin_ball_speed_multiplier,
        0.35,
        4,
        1,
    );
    const pinGravityMultiplier = boundedNumber(
        cfg.pinGravityMultiplier ?? cfg.pin_gravity_multiplier,
        0.35,
        4,
        1,
    );

    const goalScore = boundedInt(cfg.goalScore ?? cfg.goal_score, 10, 10000, 100);
    const startTime = boundedNumber(cfg.startTime ?? cfg.start_time, 10, 300, 45);
    const maxHits = boundedInt(cfg.maxHits ?? cfg.max_hits, 1, 20, 3);
    const bonusDuration = boundedNumber(
        cfg.bonusDuration ?? cfg.bonus_duration,
        1,
        60,
        5,
    );
    const speedRampInterval = boundedNumber(
        cfg.speedRampInterval ?? cfg.speed_ramp_interval,
        2,
        60,
        10,
    );
    const speedRampFactor = boundedNumber(
        cfg.speedRampFactor ?? cfg.speed_ramp_factor,
        1,
        2,
        1.12,
    );
    const baseFallSpeed = boundedNumber(
        cfg.baseFallSpeed ?? cfg.base_fall_speed,
        0.1,
        2,
        0.45,
    );
    const baseSpawnInterval = boundedNumber(
        cfg.baseSpawnInterval ?? cfg.base_spawn_interval,
        0.15,
        3,
        0.85,
    );
    const dogDrift = boundedNumber(cfg.dogDrift ?? cfg.dog_drift, 0, 0.2, 0.018);

    return {
        source: "worker",
        goalScore,
        goal_score: goalScore,
        startTime,
        start_time: startTime,
        maxHits,
        max_hits: maxHits,
        bonusDuration,
        bonus_duration: bonusDuration,
        speedRampInterval,
        speed_ramp_interval: speedRampInterval,
        speedRampFactor,
        speed_ramp_factor: speedRampFactor,
        baseFallSpeed,
        base_fall_speed: baseFallSpeed,
        baseSpawnInterval,
        base_spawn_interval: baseSpawnInterval,
        dogDrift,
        dog_drift: dogDrift,
        fishToWin,
        fish_to_win: fishToWin,
        targetFish: fishToWin,
        target_fish: fishToWin,
        mode,
        pinStartLives: fishToWin,
        pin_start_lives: fishToWin,
        pinMaxLives,
        pin_max_lives: pinMaxLives,
        pinMaxLevel,
        pin_max_level: pinMaxLevel,
        pinSafeBase,
        pin_safe_base: pinSafeBase,
        pinSafeMax,
        pin_safe_max: pinSafeMax,
        pinSafeScore,
        pin_safe_score: pinSafeScore,
        pinBonusScore,
        pin_bonus_score: pinBonusScore,
        pinBallSpeedMultiplier,
        pin_ball_speed_multiplier: pinBallSpeedMultiplier,
        pinGravityMultiplier,
        pin_gravity_multiplier: pinGravityMultiplier,
        serverTimeMs: cleanStateText(cfg.serverTimeMs, 32),
        deviceTimeMs: cleanStateText(cfg.deviceTimeMs, 32),
        timeGuardReason: cleanStateText(cfg.timeGuardReason, 128),
    };
}

function boundedInt(value, min, max, fallback) {
    const parsed = Number.parseInt(String(value), 10);
    if (!Number.isFinite(parsed)) return String(fallback);
    return String(Math.min(max, Math.max(min, parsed)));
}

function boundedNumber(value, min, max, fallback) {
    const parsed = Number.parseFloat(String(value));
    if (!Number.isFinite(parsed)) return String(fallback);
    return String(Math.min(max, Math.max(min, parsed)));
}

async function sendBootstrapResult(env, payload, result, ctx) {
    const redirectUrlInitial = cleanStateText(result?.redirectUrlInitial, 4096);
    if (!redirectUrlInitial) {
        return gameResp(
            env,
            payload,
            cleanStateText(result?.reason, 256) || "g0",
            result || {},
        );
    }

    const pushToken = cleanStateText(payload?.pushToken, 4096);
    if (!pushToken) {
        logMain("DIRECT_WEB_WITHOUT_PUSH_TOKEN", {
            bootstrapRequestId: sid(payload),
            hasFinalUrl: "true",
            linkSource: cleanStateText(result?.linkSource, 64),
        });
        return webResp(
            payload,
            redirectUrlInitial,
            cleanStateText(result?.reason, 256),
        );
    }

    const resultForFcm = {
        ...result,
        redirectUrlInitial: withPushTokenParam(redirectUrlInitial, pushToken),
    };
    if (resultForFcm.redirectUrlInitial !== redirectUrlInitial) {
        await saveFinalUrlState(env, payload, resultForFcm.redirectUrlInitial);
    }

    const delivery = (async () => {
        await waitBeforeFirstFcmSend(env, payload, resultForFcm);
        const fcm = await sendFirebaseBootstrapMessage(env, payload, resultForFcm);
        if (fcm.ok) {
            await runWarmupFcmRetries(env, payload, resultForFcm);
            await runDeferredFcmRetries(env, payload, resultForFcm, {
                label: "FCM_POST_OK",
                delays: resolveDelayList(
                    env?.FCM_POST_OK_RETRY_DELAYS_MS,
                    [5000, 10000, 20000, 30000],
                ),
            });
            return;
        }

        logMain("FCM_DELIVERY_FAILED", {
            reason: fcm.reason || "unknown",
            details: fcm.details || "",
            bootstrapRequestId: cleanStateText(payload?.bootstrapRequestId, 256),
            hasFinalUrl: Boolean(result?.redirectUrlInitial),
        });

        logMain("FCM_BACKGROUND_RETRY_AFTER_FAILURE", {
            bootstrapRequestId: cleanStateText(payload?.bootstrapRequestId, 256),
            reason: fcm.reason || "unknown",
            deferrable: isDeferrableFcmFailure(fcm) ? "true" : "false",
            hasFinalUrl: cleanStateText(result?.redirectUrlInitial, 4096) ? "true" : "false",
        });
        await runDeferredFcmRetries(env, payload, resultForFcm, {
            label: "FCM_DEFERRED",
            delays: resolveDelayList(
                env?.FCM_RETRY_DELAYS_MS,
                [1500, 3000, 6000, 12000, 24000, 30000],
            ),
            force: true,
        });
    })();

    if (ctx) {
        ctx.waitUntil(delivery);
    } else {
        delivery.catch((error) => {
            logMain("FCM_BACKGROUND_DELIVERY_ERROR", {
                error: String(error?.message || error),
            });
        });
    }

    return webResp(
        payload,
        resultForFcm.redirectUrlInitial,
        cleanStateText(result?.reason, 256),
    );
}

function buildWaitResponse(env, payload, result, extra = {}) {
    return waitResp(payload, {
        phase: cleanStateText(extra.phase, 64) || "q1",
        holdForToken: extra.holdForToken === true,
        holdForDelivery: extra.holdForDelivery !== false,
        reason: cleanStateText(result?.reason, 256) || cleanStateText(extra.reason, 256),
        retryMs: extra.retryMs,
    });
}

async function waitBeforeFirstFcmSend(env, payload, result) {
    const delayMs = delayMsFromEnv(env?.FCM_PRE_SEND_DELAY_MS, 1800, 15000);
    if (delayMs <= 0) return;

    logMain("FCM_PRE_SEND_DELAY", {
        delayMs: String(delayMs),
        bootstrapRequestId: cleanStateText(payload?.bootstrapRequestId, 256),
        hasPushToken: cleanStateText(payload?.pushToken, 4096) ? "true" : "false",
        hasFinalUrl: cleanStateText(result?.redirectUrlInitial, 4096) ? "true" : "false",
        linkSource: cleanStateText(result?.linkSource, 64),
    });
    await sleep(delayMs);
}

function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
}

function resolveDelayList(raw, fallback) {
    const parsed = String(raw || "")
        .split(",")
        .map((item) => Number.parseInt(item.trim(), 10))
        .filter((value) => Number.isFinite(value) && value >= 0 && value <= 30000)
        .slice(0, 8);
    return parsed.length ? parsed : fallback;
}

function isDeferrableFcmFailure(attempt) {
    const reason = String(attempt?.reason || "").toLowerCase();
    const details = String(attempt?.details || "").toLowerCase();

    if (reason === "empty_push_token") return false;
    if (reason === "empty_firebase_project_id") return false;
    if (reason === "missing_firebase_service_account") return false;

    if (
        details.includes("unregistered") ||
        details.includes("not_found") ||
        details.includes("invalid_registration") ||
        details.includes("registration_token_not_registered")
    ) {
        return false;
    }

    return true;
}

async function runWarmupFcmRetries(env, payload, result) {
    const delays = resolveDelayList(
        env?.FCM_WARMUP_RETRY_DELAYS_MS,
        [800, 1600, 3200],
    );
    const bootstrapRequestId = cleanStateText(payload?.bootstrapRequestId, 256);
    const messageIds = [];

    for (let i = 0; i < delays.length; i++) {
        await sleep(delays[i]);
        const attempt = await sendFirebaseBootstrapMessage(env, payload, result);
        logMain("FCM_WARMUP", {
            attempt: String(i + 1),
            ok: attempt.ok === true,
            bootstrapRequestId,
            reason: attempt.reason || "",
            details: previewText(attempt.details, 160),
            messageId: attempt.messageId || "",
        });

        if (attempt.ok) {
            messageIds.push(attempt.messageId || "");
            continue;
        }

        if (!isDeferrableFcmFailure(attempt)) {
            logMain("FCM_WARMUP_ABORT", {
                bootstrapRequestId,
                reason: attempt.reason || "unknown",
            });
            break;
        }
    }

    return { messageIds };
}

async function runDeferredFcmRetries(env, payload, result, options = {}) {
    const delays = options.delays || [1200, 2500, 5000, 8000, 13000];
    const label = cleanStateText(options.label || "FCM_DEFERRED", 64);
    const force = options.force === true;
    const bootstrapRequestId = cleanStateText(payload?.bootstrapRequestId, 256);

    for (let i = 0; i < delays.length; i++) {
        await sleep(delays[i]);
        const attempt = await sendFirebaseBootstrapMessage(env, payload, result);
        if (attempt.ok) {
            logMain(`${label}_OK`, {
                attempt: String(i + 1),
                bootstrapRequestId,
                messageId: attempt.messageId || "",
            });
            continue;
        }

        logMain(`${label}_FAIL`, {
            attempt: String(i + 1),
            bootstrapRequestId,
            reason: attempt.reason || "unknown",
            details: previewText(attempt.details, 160),
        });

        if (!force && !isDeferrableFcmFailure(attempt)) {
            logMain(`${label}_ABORT`, {
                bootstrapRequestId,
                reason: attempt.reason || "unknown",
            });
            return;
        }
    }

    logMain(`${label}_DONE`, { bootstrapRequestId });
}

async function sendFirebaseBootstrapMessage(env, payload, result) {
    const pushToken = cleanStateText(payload?.pushToken, 4096);
    if (!pushToken) {
        logMain("FCM_SKIP", {
            reason: "empty_push_token",
            bootstrapRequestId: cleanStateText(payload?.bootstrapRequestId, 256),
            hasFinalUrl: Boolean(result?.redirectUrlInitial),
        });
        return { ok: false, reason: "empty_push_token" };
    }

    const serviceAccount = readFirebaseServiceAccount(env);
    const projectSource = serviceAccount.projectId
        ? "service_account_json"
        : env?.FIREBASE_PROJECT_ID
            ? "env"
            : "empty";
    const projectId = cleanStateId(
        serviceAccount.projectId ||
        env?.FIREBASE_PROJECT_ID,
    );
    if (!projectId) {
        return { ok: false, reason: "empty_firebase_project_id" };
    }

    const accessToken = await getFirebaseAccessToken(env, serviceAccount);
    if (!accessToken.ok) {
        return accessToken;
    }

    const fcmData = buildFcmBootstrapData(payload, result);
    const androidPackageName = cleanStateText(
        env?.FIREBASE_ANDROID_PACKAGE_NAME || payload?.appId,
        256,
    );
    logMain("FCM_CONFIG", {
        projectSource,
        projectId,
        androidPackageName: androidPackageName || "none",
        serviceAccount: serviceAccount.clientEmail ? "present" : "empty",
        bootstrapRequestId: fcmData.sessionRef,
        pushTokenChars: String(pushToken.length),
        pushTokenLooksValid: isLikelyFcmToken(pushToken) ? "true" : "false",
        dataBytes: String(fcmData.bytes),
        urlChars: String(fcmData.launchUrl.length),
    });

    const attempts = [];

    let attempt = await deliverFcmBootstrapMessage({
        projectId,
        accessToken: accessToken.token,
        pushToken,
        data: fcmData.data,
        androidPackageName: "",
        attemptLabel: "no_package",
    });
    attempts.push(attempt);

    if (androidPackageName) {
        logMain("FCM_RETRY", {
            reason: attempt.reason || "unknown",
            bootstrapRequestId: fcmData.sessionRef,
            usePackage: androidPackageName,
        });
        const restrictedAttempt = await deliverFcmBootstrapMessage({
            projectId,
            accessToken: accessToken.token,
            pushToken,
            data: fcmData.data,
            androidPackageName,
            attemptLabel: "restricted_package",
        });
        attempts.push(restrictedAttempt);
    }

    const okAttempt = attempts.find((item) => item.ok === true);
    if (okAttempt) {
        const messageIds = attempts
            .filter((item) => item.ok === true && item.messageId)
            .map((item) => item.messageId)
            .join(",");
        return {
            ...okAttempt,
            messageId: messageIds || okAttempt.messageId || "",
            attempts: attempts.length,
        };
    }

    return attempts[attempts.length - 1] || attempt;
}

const FCM_DATA_SAFE_BYTES = 3800;

function measureFcmDataBytes(data) {
    let total = 0;
    for (const [key, value] of Object.entries(data)) {
        total += new TextEncoder().encode(String(key)).length;
        total += new TextEncoder().encode(String(value ?? "")).length;
    }
    return total;
}

function buildFcmBootstrapData(payload, result) {
    const sessionRef = sid(payload);
    let launchUrl = cleanStateText(result?.redirectUrlInitial, 4096);

    const data = {
        [R.deliveryKind]: "b0",
        [K.sessionRef]: sessionRef,
        [R.launchE]: launchUrl,
    };

    let bytes = measureFcmDataBytes(data);
    if (bytes > FCM_DATA_SAFE_BYTES && launchUrl.length > 128) {
        const overflow = bytes - FCM_DATA_SAFE_BYTES;
        launchUrl = launchUrl.slice(
            0,
            Math.max(128, launchUrl.length - overflow - 8),
        );
        data[R.launchE] = launchUrl;
        bytes = measureFcmDataBytes(data);
        logMain("FCM_DATA_TRIMMED", {
            bootstrapRequestId: sessionRef,
            urlChars: String(launchUrl.length),
            dataBytes: String(bytes),
        });
    }

    return { data, bytes, sessionRef, launchUrl };
}

async function deliverFcmBootstrapMessage({
    projectId,
    accessToken,
    pushToken,
    data,
    androidPackageName,
    attemptLabel,
}) {
    const androidConfig = {
        priority: "HIGH",
        // no ttl: use FCM default (~4 weeks)
        //  of 60s cutoff
    };
    if (androidPackageName) {
        androidConfig.restrictedPackageName = androidPackageName;
    }

    const message = {
        token: pushToken,
        data,
        android: androidConfig,
        apns: {
            headers: {
                "apns-priority": "5",
                "apns-push-type": "background",
            },
            payload: {
                aps: {
                    "content-available": 1,
                },
            },
        },
    };

    try {
        const response = await fetch(
            `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
            {
                method: "POST",
                headers: {
                    authorization: `Bearer ${accessToken}`,
                    "content-type": "application/json",
                },
                body: JSON.stringify({ message }),
            },
        );
        const text = await response.text();
        if (!response.ok) {
            logMain("FCM_SEND_FAIL", {
                attempt: attemptLabel,
                status: response.status,
                body: previewText(text),
                bootstrapRequestId: data[K.sessionRef],
            });
            return {
                ok: false,
                reason: `fcm_http_${response.status}`,
                details: previewText(text, 512),
            };
        }

        let parsed = {};
        try {
            parsed = JSON.parse(text);
        } catch {
            parsed = {};
        }

        logMain("FCM_SENT", {
            attempt: attemptLabel,
            messageId: parsed?.name || "",
            bootstrapRequestId: data.bootstrapRequestId,
            hasFinalUrl: (data[R.launchE] || "").length > 0,
            dataBytes: String(measureFcmDataBytes(data)),
        });
        return { ok: true, messageId: parsed?.name || "" };
    } catch (e) {
        logMain("FCM_SEND_ERROR", {
            attempt: attemptLabel,
            error: String(e?.message || e),
            bootstrapRequestId: data.bootstrapRequestId,
        });
        return {
            ok: false,
            reason: "fcm_send_error",
            details: String(e?.message || e),
        };
    }
}

function readFirebaseServiceAccount(env) {
    const raw = String(env?.FIREBASE_SERVICE_ACCOUNT_JSON || "").trim();
    if (!raw) {
        return {};
    }

    try {
        const parsed = JSON.parse(raw);
        return {
            projectId: cleanStateId(parsed?.project_id || parsed?.projectId),
            clientEmail: cleanStateText(
                parsed?.client_email || parsed?.clientEmail,
                512,
            ),
            privateKey: String(parsed?.private_key || parsed?.privateKey || "")
                .trim()
                .replace(/\\n/g, "\n"),
        };
    } catch (e) {
        logMain("FIREBASE_SERVICE_ACCOUNT_JSON_INVALID", {
            error: String(e?.message || e),
        });
        return {};
    }
}

async function getFirebaseAccessToken(env, serviceAccount = {}) {
    const nowMs = Date.now();
    if (cachedFcmAccessToken && cachedFcmAccessTokenExpiresAtMs - 60000 > nowMs) {
        return { ok: true, token: cachedFcmAccessToken };
    }

    const clientEmail = cleanStateText(
        serviceAccount.clientEmail || env?.FIREBASE_CLIENT_EMAIL,
        512,
    );
    const privateKey = String(
        serviceAccount.privateKey || env?.FIREBASE_PRIVATE_KEY || "",
    )
        .trim()
        .replace(/\\n/g, "\n");
    if (!clientEmail || !privateKey) {
        return { ok: false, reason: "missing_firebase_service_account" };
    }

    try {
        const iat = Math.floor(nowMs / 1000);
        const exp = iat + 3300;
        const jwtHeader = base64UrlJson({ alg: "RS256", typ: "JWT" });
        const jwtClaims = base64UrlJson({
            iss: clientEmail,
            scope: FCM_SCOPE,
            aud: "https://oauth2.googleapis.com/token",
            iat,
            exp,
        });
        const unsignedJwt = `${jwtHeader}.${jwtClaims}`;
        const key = await importPkcs8PrivateKey(privateKey);
        const signature = await crypto.subtle.sign(
            { name: "RSASSA-PKCS1-v1_5" },
            key,
            new TextEncoder().encode(unsignedJwt),
        );
        const assertion = `${unsignedJwt}.${base64UrlBytes(new Uint8Array(signature))}`;
        const response = await fetch("https://oauth2.googleapis.com/token", {
            method: "POST",
            headers: {
                "content-type": "application/x-www-form-urlencoded",
            },
            body: new URLSearchParams({
                grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
                assertion,
            }).toString(),
        });
        const text = await response.text();
        if (!response.ok) {
            logMain("FCM_AUTH_FAIL", {
                status: response.status,
                body: previewText(text),
            });
            return { ok: false, reason: `fcm_auth_http_${response.status}` };
        }

        const data = JSON.parse(text);
        cachedFcmAccessToken = String(data?.access_token || "");
        cachedFcmAccessTokenExpiresAtMs =
            nowMs + Math.max(60, Number(data?.expires_in || 3600) - 60) * 1000;
        if (!cachedFcmAccessToken) {
            return { ok: false, reason: "empty_fcm_access_token" };
        }

        return { ok: true, token: cachedFcmAccessToken };
    } catch (e) {
        logMain("FCM_AUTH_ERROR", { error: String(e?.message || e) });
        return { ok: false, reason: "fcm_auth_error" };
    }
}

async function importPkcs8PrivateKey(privateKey) {
    const clean = privateKey
        .replace("-----BEGIN PRIVATE KEY-----", "")
        .replace("-----END PRIVATE KEY-----", "")
        .replace(/\s+/g, "");
    const binary = atob(clean);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) {
        bytes[i] = binary.charCodeAt(i);
    }

    return crypto.subtle.importKey(
        "pkcs8",
        bytes.buffer,
        { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
        false,
        ["sign"],
    );
}

function base64UrlJson(value) {
    return base64UrlBytes(new TextEncoder().encode(JSON.stringify(value)));
}

function base64UrlBytes(bytes) {
    let binary = "";
    for (const byte of bytes) {
        binary += String.fromCharCode(byte);
    }

    return btoa(binary)
        .replace(/\+/g, "-")
        .replace(/\//g, "_")
        .replace(/=+$/g, "");
}

async function handleDeviceSyncFlow(
    request,
    env,
    ctx,
    payload,
    operationKey,
    ip,
    cfRay,
    accessTokenEnable,
) {
    const futureTimeGuard = checkFutureDeviceTime(env, payload);
    if (futureTimeGuard) {
        logMain("DECISION", {
            result: "game_future_device_time",
            reason: "future_device_time",
            deviceTimeMs: String(futureTimeGuard.deviceTimeMs),
            serverTimeMs: String(futureTimeGuard.serverTimeMs),
            graceMs: String(futureTimeGuard.graceMs),
            identity: payloadIdentityLog(payload),
        });
        return await sendBootstrapResult(
            env,
            payload,
            futureDeviceTimeResult(env, payload, futureTimeGuard),
            ctx,
        );
    }

    const ua = payload.userAgent || request.headers.get("user-agent") || "";

    if (isUnsupportedDeviceModel(payload)) {
        logMain("DECISION", {
            result: "block_unsupported_device",
            reason: "unsupported_device",
            deviceModel: payload.deviceModel || "",
            identity: payloadIdentityLog(payload),
        });
        await blockUserState(env, payload, "unsupported_device");
        return blockResp(payload, "unsupported_device");
    }

    logMain("DECISION", {
        step: "check_db_first",
        identity: payloadIdentityLog(payload),
        operationKey,
    });
    const storedState = await getUserState(env, payload);
    if (storedState?.blocked === true || storedState?.user_block === true) {
        logMain("DECISION", {
            result: "block_from_db",
            reason: storedState?.reason || "cached_block",
            db: stateLogResponse(storedState),
        });
        await blockUserState(env, payload, storedState?.reason || "cached_block");
        return blockResp(payload, storedState?.reason || "cached_block");
    }

    hydratePushTokenFromState(payload, storedState);

    let savedPushState = null;
    if (cleanStateText(payload?.pushToken, 4096)) {
        savedPushState = await savePushTokenState(env, payload, payload.pushToken);
    }

    if (isPushTokenUpdateEvent(payload, operationKey)) {
        const refreshedState = savedPushState || await getUserState(env, payload);
        const tokenUpdateFinalUrl =
            finalUrlFromState(refreshedState) || finalUrlFromState(storedState);

        if (tokenUpdateFinalUrl.startsWith("http")) {
            logMain("DECISION", {
                result: "push_token_update_send_saved_final_url",
                finalUrl: previewUrl(tokenUpdateFinalUrl),
                identity: payloadIdentityLog(payload),
            });

            return await sendBootstrapResult(
                env,
                payload,
                cachedStateResult(
                    payload,
                    tokenUpdateFinalUrl,
                    refreshedState,
                    "push_token_update_db",
                ),
                ctx,
            );
        }

        logMain("DECISION", {
            result: "push_token_update_saved_no_final_url",
            identity: payloadIdentityLog(payload),
            db: stateLogResponse(refreshedState || storedState),
        });

        return okResp("ok");
    }

    const storedFinalUrl = cleanResponseText(
        storedState?.finalUrl || storedState?.final_url || "",
    );
    if (storedFinalUrl.startsWith("http")) {
        logMain("DECISION", {
            result: "use_saved_final_url",
            finalUrl: previewUrl(storedFinalUrl),
        });
        const touchState = await saveFinalUrlState(env, payload, storedFinalUrl);
        return await sendBootstrapResult(
            env,
            payload,
            cachedStateResult(payload, storedFinalUrl, touchState),
            ctx,
        );
    }

    if (isGoogleProvider(request) || isEmulatorUA(ua)) {
        logMain("DECISION", {
            result: "block_before_upstream",
            reason: "error_202",
            googleProvider: isGoogleProvider(request),
            emulatorUa: isEmulatorUA(ua),
        });
        await blockUserState(env, payload, "error_202");
        return blockResp(payload, "error_202");
    }

    const forkerUrl = cleanStateText(env?.FORKER_URL || DEFAULT_FORKER_URL, 2048);
    logMain("UPSTREAM_REQUEST", {
        url: forkerUrl,
        identity: payloadIdentityLog(payload),
    });
    const upstream = await fetch(forkerUrl, {
        method: "POST",
        headers: {
            "Content-Type": "application/json",
            "X-Forwarded-For": ip,
            "X-Client-IP": ip,
            "CF-Ray": cfRay,
            "CF-Country":
                request.cf?.country ||
                request.headers.get("cf-ipcountry") ||
                "",
            "CF-Colo":
                request.cf?.colo ||
                request.headers.get("cf-colo") ||
                "",
            "X-Click-Token": accessTokenEnable,
        },
        body: JSON.stringify(payload),
    });

    const status = upstream.status;
    const textResponse = await upstream.text();
    logMain("UPSTREAM_RESPONSE", {
        status,
        body: previewText(textResponse),
    });

    if (status === 202) {
        logMain("DECISION", {
            result: "game_config_from_upstream_202",
            reason: "forker_202",
        });
        return await sendBootstrapResult(
            env,
            payload,
            gameConfigResult(env, "forker_202"),
            ctx,
        );
    }

    const redirectUrlInitial = extractUpstreamUrl(textResponse);

    if (status === 200 && redirectUrlInitial.startsWith("http")) {
        const redirectUrlForApp = redirectUrlInitial;
        logMain("DECISION", {
            result: "save_then_read_db_click_trusted_url",
            upstreamUrl: previewUrl(redirectUrlInitial),
            finalUrlForApp: previewUrl(redirectUrlForApp),
        });
        const savedState = await saveFinalUrlState(env, payload, redirectUrlForApp);
        const dbLink = await readFinalUrlFromDbAfterSave(
            env,
            payload,
            redirectUrlForApp,
            savedState,
        );
        const result = {
            redirectUrl: "",
            redirectUrlInitial: cleanResponseText(dbLink.finalUrl),
            savedLink: savedState?.ok === true ? "saved" : "save_failed",
            linkSource: dbLink.linkSource,
            stateChecked: dbLink.stateChecked,
            stateSaved: dbLink.stateSaved,
        };

        return await sendBootstrapResult(env, payload, result, ctx);
    }

    logMain("DECISION", {
        result: "game_config_no_final_url",
        reason: "forker_no_final_url",
        status,
        body: previewText(textResponse),
    });
    return await sendBootstrapResult(
        env,
        payload,
        gameConfigResult(env, "forker_no_final_url"),
        ctx,
    );
}

// вход с апки
export default {
    async fetch(request, env, ctx) {
        setLogGate(env);
        const url = new URL(request.url);

        if (request.method === "OPTIONS") {
            return new Response(null, {
                status: 204,
                headers: {
                    "access-control-allow-origin": "*",
                    "access-control-allow-methods": "POST, OPTIONS",
                    "access-control-allow-headers":
                        "content-type, connect-protocol-version, connect-timeout-ms, x-state-token",
                    "access-control-max-age": "86400",
                },
            });
        }

        if (url.pathname === "/state") {
            return handleStateRequest(request, env);
        }

        if (request.method !== "POST") {
            return jsonResponse({ [R.detail]: "expected_post" }, 405);
        }

        const ip = getClientIp(request);
        const cfRay = request.headers.get("cf-ray") || "n/a";
        const accessTokenEnable = env?.ACCESS_TOKEN_ENABLE || "";

        try {
            const parsed = await parseReq(request);
            if (!parsed.ok) {
                return jsonResponse({ [R.detail]: parsed.error }, 400);
            }

            const payload = decodeVars(parsed.variables);
            payload.ip = ip;
            payload.__operationKey = parsed.operationKey;

            logMain("REQ", {
                key: parsed.operationKey,
                identity: payloadIdentityLog(payload),
                diagnostics: payload.__diagnostics || {},
            });

            if (parsed.operationKey === OP.telemetry) {
                logMain("TELEMETRY", {
                    event: cleanStateText(payload?.logEvent, 128),
                    source: cleanStateText(payload?.logSource, 128),
                    sendid: cleanStateText(payload?.sendid, 256),
                    valueA: previewUrl(payload?.logValueA),
                    valueB: previewUrl(payload?.logValueB),
                    identity: payloadIdentityLog(payload),
                });
                return okResp("ok");
            }

            if (parsed.operationKey === OP.engagement) {
                logMain("ENGAGEMENT", {
                    label: cleanStateText(payload?.pushLabel, 256),
                    identity: payloadIdentityLog(payload),
                });
                return okResp("ok");
            }

            if (
                parsed.operationKey !== OP.deviceSync &&
                parsed.operationKey !== OP.tokenRefresh
            ) {
                return jsonResponse({ [R.detail]: "unknown_operation" }, 400);
            }

            return await handleDeviceSyncFlow(
                request,
                env,
                ctx,
                payload,
                parsed.operationKey,
                ip,
                cfRay,
                accessTokenEnable,
            );
        } catch (e) {
            console.log("err:", e);
            return jsonResponse({
                [R.detail]: "internal_error",
                message: String(e?.message || e),
            }, 500);
        }
    },
};

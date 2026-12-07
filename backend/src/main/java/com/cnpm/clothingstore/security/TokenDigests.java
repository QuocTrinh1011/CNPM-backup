package com.cnpm.clothingstore.security;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;

public final class TokenDigests {
    private TokenDigests() {}

    public static String sha256(String value) {
        try {
            byte[] digest =
                    MessageDigest.getInstance("SHA-256")
                            .digest(value.getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder();
            for (byte item : digest) hex.append(String.format("%02x", item));
            return hex.toString();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}

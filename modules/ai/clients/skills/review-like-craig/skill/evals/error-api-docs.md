# Proposed Java service error API

We are adding typed errors to the billing service so callers can decide whether to retry.

```java
public class BillingError {
    private final String code;
    private final String message;
    private final String internalTraceId;

    public BillingError(String code, String message, String internalTraceId) {
        this.code = code;
        this.message = message;
        this.internalTraceId = internalTraceId;
    }

    public String getCode() { return code; }
    public String getMessage() { return message; }
    public String getInternalTraceId() { return internalTraceId; }
}

public class BillingException extends RuntimeException {
    private final BillingError error;

    public BillingException(BillingError error) {
        super(error.getMessage());
        this.error = error;
    }

    public BillingError getError() { return error; }

    public boolean canRetry() {
        return "RETRYABLE".equals(error.getCode()) || "INTERNAL".equals(error.getCode());
    }
}

public interface BillingService {
    /**
     * Charges the account.
     * Throws BillingException on error.
     */
    ChargeResult charge(AccountId account, Money amount);
}
```

Error codes today:

- `INVALID_REQUEST` – caller sent bad data.
- `RETRYABLE` – transient problem, caller should retry.
- `INTERNAL` – everything else; includes `internalTraceId`.

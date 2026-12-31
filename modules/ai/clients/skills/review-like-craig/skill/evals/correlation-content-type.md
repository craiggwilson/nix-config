# Change to set x-request-id on outgoing requests

We want every outgoing request to carry a correlation ID when one is available.

Before:

```go
func (c *Client) PostJSON(ctx context.Context, url string, body io.Reader) (*http.Response, error) {
    req, err := http.NewRequestWithContext(ctx, http.MethodPost, url, body)
    if err != nil {
        return nil, err
    }
    req.Header.Set("content-type", "application/json")
    req.Header.Set("x-request-id", getCorrelationID(ctx))
    return c.base.Do(req)
}
```

After:

```go
func (c *Client) PostJSON(ctx context.Context, url string, body io.Reader, requestID string) (*http.Response, error) {
    req, err := http.NewRequestWithContext(ctx, http.MethodPost, url, body)
    if err != nil {
        return nil, err
    }
    req.Header.Set("x-request-id", requestID)
    return c.base.Do(req)
}
```

Callers:

```go
// batch caller: no correlation ID available
resp, err := client.PostJSON(context.Background(), batchURL, body, "missing")

// caller with incoming request
resp, err := client.PostJSON(ctx, apiURL, body, getCorrelationID(ctx))
```

# Go query result cache

We are adding optional result caching so repeated valid queries avoid re-execution. Invalid queries return (nil, error).

```go
func (r *queryRunner) Run(ctx context.Context, query string, opts RunOptions) (*Result, error) {
    normalized := normalize(query)

    if opts.CacheResult {
        key := hash(normalized)
        if cached, ok := r.resultCache.Get(key); ok {
            return cached, nil
        }
    }

    result, err := r.exec(ctx, normalized)
    // exec returns (nil, error) for invalid queries

    result.Label = normalized

    if opts.CacheResult {
        key := hash(normalized)
        r.resultCache.Set(key, result)
    }

    return result, err
}
```

`normalize` removes comments and extra whitespace. `CacheResult` defaults to false.

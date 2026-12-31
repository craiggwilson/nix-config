# Java import configuration

We are making the batch size configurable for the import pipeline.

```java
public interface BatchSettings {
    int getBatchSize();
}

public class ImportConfiguration implements BatchSettings {
    private int batchSize;

    public ImportConfiguration(int batchSize) {
        if (batchSize <= 0 || batchSize > 1000) {
            throw new IllegalArgumentException("batchSize must be between 1 and 1000");
        }
        this.batchSize = batchSize;
    }

    public int getBatchSize() { return batchSize; }

    public void setBatchSize(int batchSize) {
        this.batchSize = batchSize;
    }
}
```

The pipeline uses it through the constructor:

```java
public ImportPipeline(BatchSettings config, Store store) {
    this.config = config;
    this.store = store;
}
```

`BatchSettings` was added to let tests supply small batch sizes. `ImportConfiguration` is the only implementation. Tests also set up edge cases like this:

```java
ImportConfiguration config = new ImportConfiguration(100);
config.setBatchSize(0);
ImportPipeline pipeline = new ImportPipeline(config, store);
```

No production caller uses `setBatchSize`.

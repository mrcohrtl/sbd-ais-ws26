# Exercise 9

## 1. Run the example
```
tables logs created; Pinot reads the topic `logs` (2,000,000 records) into them
  ...  -2 s  records read: logs: starting
  ...  17 s  records read: logs: starting
  ... all of the topic read after 35 s
   48 s  writing 2,000 live records/s into `logs` for 60 s; from 5 s on, 50 screens refresh the dashboard every 5 s (10 refreshes/s, both panels)
   61 s  the dashboard cannot keep up (queries pile up): load stopped after 8 s; waiting for the queries still running
  108 s  120,000 live records written (6,018 late); waiting until Pinot has read them

THE CHECK: Pinot read the topic (2,000,000 records before the check) into logs in 35 s;
           then 120,000 live records in 60 s, 6,018 of them late (by up to 30 s),
           while 50 screens refreshed the dashboard every 5 s (10 refreshes/s, both panels).
THE TRUTH: counted over every live record written, late ones included, in 5 complete 10-second intervals:
           139 problems (crash report) and 15 rows (error rate).

FAST: each panel answers in at most 100 ms (p95), at 10 refreshes/s
  crash report: time per answer, 50 screens refreshing      p50 5,000 ms · p95 5,000 ms       NOT MET
    time per answer alone (one query, nothing else running) 1,180 ms
    answers that failed or took over 5 s                    79 of 81
  error rate: time per answer, 50 screens refreshing        p50 5,000 ms · p95 5,000 ms       NOT MET
    time per answer alone (one query, nothing else running) 62 ms
    answers that failed or took over 5 s                    72 of 81
    the screens stopped after 8 s of 45 s                   queries piled up

SCALES: each panel touches at most 1,000,000 records per query (scanned to find the rows + read),
        so that it stays fast when the log grows
  crash report: records touched per query                   2,039,994                         NOT MET
    values scanned to find the rows (filter)                2,033,332
    records read (the rows found)                           6,662
    values read to count them (aggregate)                   13,324
  error rate: records touched per query                     2,000,000                         NOT MET
    values scanned to find the rows (filter)                0
    records read (the rows found)                           2,000,000
    values read to count them (aggregate)                   4,000,000

FRESH: a record counts on the dashboard at most 5 s after it was written (p95)
  delay until a live record counts (error rate)             p50 0.1 s · p95 0.1 s             MET

CORRECT: at least 99 % of the rows of each panel right, late records included
  crash report: rows right                                  139 of 139 (100.0 %)              MET
  error rate: rows right                                    15 of 15 (100.0 %)                MET

NEW QUESTIONS: answered from the table `logs` within 5 s, without changing any table
  what happened to one user? (their last 20 failures)       11 ms                             MET
  which IP addresses caused the most vulnerability alerts?  717 ms                            MET

COST: what the tables store
  logs: rows                                                2,120,000
  logs: size of its sealed segments                         407 MB

RESULT: NOT fast · NOT scales · fresh · correct · new questions answered

```

### Which requirements are not met?
The fast and the sales requirements are not met by the initial setup.

The crash report is mostly doing finding rows and error rate is only counting rows.

### segments("logs")
```
segment                                        records   Kafka offsets (partition: from - to)   state
logs__0__0__20261209T1305Z                      100000   0: 0 - 100000                          sealed (on disk, final)
logs__0__1__20261209T1306Z                      100000   0: 100000 - 200000                     sealed (on disk, final)
logs__0__2__20261209T1306Z                      100000   0: 200000 - 300000                     sealed (on disk, final)
logs__0__3__20261209T1306Z                      100000   0: 300000 - 400000                     sealed (on disk, final)
logs__0__4__20261209T1306Z                      100000   0: 400000 - 500000                     sealed (on disk, final)
logs__0__5__20261209T1306Z                       57917   0: 500000 - ...                        consuming (in memory, queryable, still growing)
logs__1__0__20261209T1305Z                      100000   1: 0 - 100000                          sealed (on disk, final)
logs__1__1__20261209T1306Z                      100000   1: 100000 - 200000                     sealed (on disk, final)
logs__1__2__20261209T1306Z                      100000   1: 200000 - 300000                     sealed (on disk, final)
logs__1__3__20261209T1306Z                      100000   1: 300000 - 400000                     sealed (on disk, final)
logs__1__4__20261209T1306Z                      100000   1: 400000 - 500000                     sealed (on disk, final)
logs__1__5__20261209T1306Z                       33746   1: 500000 - ...                        consuming (in memory, queryable, still growing)
logs__2__0__20261209T1305Z                      100000   2: 0 - 100000                          sealed (on disk, final)
logs__2__1__20261209T1306Z                      100000   2: 100000 - 200000                     sealed (on disk, final)
logs__2__2__20261209T1306Z                      100000   2: 200000 - 300000                     sealed (on disk, final)
logs__2__3__20261209T1306Z                      100000   2: 300000 - 400000                     sealed (on disk, final)
logs__2__4__20261209T1306Z                      100000   2: 400000 - 500000                     sealed (on disk, final)
logs__2__5__20261209T1306Z                       29261   2: 500000 - ...                        consuming (in memory, queryable, still growing)
logs__3__0__20261209T1305Z                      100000   3: 0 - 100000                          sealed (on disk, final)
logs__3__1__20261209T1306Z                      100000   3: 100000 - 200000                     sealed (on disk, final)
logs__3__2__20261209T1306Z                      100000   3: 200000 - 300000                     sealed (on disk, final)
logs__3__3__20261209T1306Z                      100000   3: 300000 - 400000                     sealed (on disk, final)
logs__3__4__20261209T1306Z                       99076   3: 400000 - ...                        consuming (in memory, queryable, still growing)
```

Pinot tracks how far it has read so far in the ZooKeeper that stores metadata including the segments offsets. Additionally the Pinot-Real-Time Server keeps track the live reading position.

The architecture from Exercise 7 that comes closest to this setup would be Architecture A (State File).


## 2. Design


### Crash report

For the crash report I choose Inverted Index and Test Index.

- Inverted Index
    - To find the rows in the prefiltered table faster
    - Meets the FAST requirement
- Text Index
    - To avoid scanning the whole table, we filter beforehand
    - Meets the SCALES requirement
    

### Error rate

For the error rate I choose Ingestion Transform alongside a Star-Tree-Index.

- Ingestion Transform
    - By adding a new column interval_start, the time that was needed for calculating in which window the row falls is saved in the counting process.
    - Meets the FAST requirement
- Star-Tree-Index
    - By pre counting each segement, time is saved as the rows are already counted
    - I choose it over the Rollup Table, because i prefer 1 clean table instead of 2 and with Star-Tree we only read once form Kafka and not twice as with Rollup Table. The time advantage of Rollup Table is not enough to be picked here.
    - Meets the SCALES requirement as we read from precomputed totals for each segment.
    - Meets FAST requirement

### Cost (What the tables store)
- logs table
- inverted index
- text index
- interval_start
- severe_crash columns
- star-tree index

### What to change for a new panel for crashes of any severity
The table and the schema remain the same, only a new query regarding the new task is needed. 


### How my design works

- **Crash report:** its work is filtering and locating a small set of matching raw log rows. It should happen at write time when indexing segments in the main logs table (so query time only reads matching row IDs instead of scanning full columns) ·
  features: Inverted Index (for fast filtering without scanning all column values, meeting FAST and SCALES) and Text Index (to avoid scanning the whole table, meeting FAST and SCALES).
- **Error rate:** its work is grouping logs into time windows and counting large volumes of rows · it should happen at write time in the logs table
  features: Ingestion Transform (interval_start, precomputing the time bucket on ingestion, meeting FAST) and Star-Tree Index (pre-counting sealed segments so queries read precomputed totals instead of scanning millions of rows, meeting FAST and SCALES).
- **An alternative I rejected, and why:** Rollup Table — although it pre-aggregates continuously at ingestion time, it requires maintaining a second table and reading from Kafka twice. Keeping one clean table with a Star-Tree Index already keeps touched records/values well under the 1,000,000 limit without the extra table.


## 3. Implement

```python
schema = copy.deepcopy(SCHEMA)
logs = realtime_table(schema)

# add new transformed dimension columns
schema.setdefault("dimensionFieldSpecs", []).extend([INTERVAL_START, SEVERE_CRASH])

# ingestionConfig: add transforms
logs["ingestionConfig"] = {"transformConfigs": TRANSFORMS}

# tableIndexConfig: add inverted index, raw content, and star-tree index
table_index_cfg = logs.setdefault("tableIndexConfig", {})
table_index_cfg.update(INVERTED_INDEX)
table_index_cfg.update(RAW_CONTENT)
table_index_cfg["starTreeIndexConfigs"] = [STAR_TREE]

# text index as fieldConfigList
logs["fieldConfigList"] = TEXT_INDEX

TABLES = [(schema, logs)]

# updated to use interval_start and TEXT_MATCH
CRASH_REPORT = """
SELECT interval_start, user_id, COUNT(*) AS crash_count
FROM logs
WHERE TEXT_MATCH(content, 'crash') AND severity IN ('High', 'Critical')
GROUP BY interval_start, user_id
HAVING COUNT(*) > 2
LIMIT 100000"""

ERROR_RATE = """
SELECT interval_start, status, COUNT(*) AS records
FROM logs
GROUP BY interval_start, status
LIMIT 100000"""
```

## 4. Check it

```
tables logs created; Pinot reads the topic `logs` (2,240,000 records) into them
  ...   0 s  records read: logs: starting
  ...  16 s  records read: logs: 843,714
  ...  32 s  records read: logs: 1,788,231
  ... all of the topic read after 41 s
   46 s  writing 2,000 live records/s into `logs` for 60 s; from 5 s on, 50 screens refresh the dashboard every 5 s (10 refreshes/s, both panels)
   96 s  450 dashboard refreshes done; waiting for the last answers
  106 s  120,000 live records written (6,018 late); waiting until Pinot has read them

THE CHECK: Pinot read the topic (2,240,000 records before the check) into logs in 41 s;
           then 120,000 live records in 60 s, 6,018 of them late (by up to 30 s),
           while 50 screens refreshed the dashboard every 5 s (10 refreshes/s, both panels).
THE TRUTH: counted over every live record written, late ones included, in 5 complete 10-second intervals:
           141 problems (crash report) and 15 rows (error rate).

FAST: each panel answers in at most 100 ms (p95), at 10 refreshes/s
  crash report: time per answer, 50 screens refreshing      p50 20 ms · p95 31 ms             MET
    time per answer alone (one query, nothing else running) 85 ms
  error rate: time per answer, 50 screens refreshing        p50 9 ms · p95 16 ms              MET
    time per answer alone (one query, nothing else running) 30 ms

SCALES: each panel touches at most 1,000,000 records per query (scanned to find the rows + read),
        so that it stays fast when the log grows
  crash report: records touched per query                   14,724                            MET
    values scanned to find the rows (filter)                0
    records read (the rows found)                           14,724
    values read to count them (aggregate)                   29,448
  error rate: records touched per query                     240,192                           MET
    values scanned to find the rows (filter)                0
    records read (the rows found)                           240,192
    values read to count them (aggregate)                   480,576

FRESH: a record counts on the dashboard at most 5 s after it was written (p95)
  delay until a live record counts (error rate)             p50 0.0 s · p95 0.1 s             MET

CORRECT: at least 99 % of the rows of each panel right, late records included
  crash report: rows right                                  141 of 141 (100.0 %)              MET
  error rate: rows right                                    15 of 15 (100.0 %)                MET

NEW QUESTIONS: answered from the table `logs` within 5 s, without changing any table
  what happened to one user? (their last 20 failures)       8 ms                              MET
  which IP addresses caused the most vulnerability alerts?  234 ms                            MET

COST: what the tables store
  logs: rows                                                2,360,000
  logs: size of its sealed segments                         255 MB

RESULT: fast · scales · fresh · correct · new questions answered
```

Every requirement is MET so we are happy :)

## 5. Look inside

## Crash Report (ui-stats.png)

#### My version
- timeUsedMs
    - 16
- numDocsScanned
    - 18755
- numEntriesScannedInFilter
    - 0
- numEntriesScannedPostFilter
    - 37510

#### Initial version
- timeUsedMs
    - 377
- numDocsScanned
    - 18755
- numEntriesScannedInFilter
    - 786005
- numEntriesScannedPostFilter
    - 37510

The new version is much faster and doesn't need to filter the entries because of TEXT_MATCH.

![alt text](ui-stats.png)

### Explain plan for crash report

![alt text](ui-plan.png)

Finds the rows: FILTER_TEXT_INDEX and FILTER_INVERTED_INDEX

Counts the rows: GROUP_BY with count(*)


### Segment logs

![alt text](ui-segment.png)


### How much less work does your faster panel do than the example's, and which operator of the plan does it? 
My version scans 0 entries during filtering compared to over 700,000 of the example version. The filtering is done with the text and inverted indexes. 


### Where does Pinot remember how far it has read the topic (which architecture of Exercise 7 is that)? 
Pinot tracks how far it has read so far in the ZooKeeper that stores metadata including the segments offsets. Additionally the Pinot-Real-Time Server keeps track the live reading position.

The architecture from Exercise 7 that comes closest to this setup would be Architecture A (State File).


### Why are late records counted without a watermark, and what does that cost compared with Exercise 8?
Pinot stores every event in interval_start and never seals windows, so queries always include late arrivals. In exercise 8 watermarks we had a fixed window (30s) and everything that arrived later was ignored, here we include every row no matter how late it arrives, at the cost of re-aggregating table rows on every query instead of computing each window once.

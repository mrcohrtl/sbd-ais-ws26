# Exercise 4
Marco Hartl

## 1. Start of the PostgreSQL docker container

**Create Volume**
```
docker volume create pg18_data
```

**Run the container in detached mode - Passing environment variables - Port mapping - Mounting the volume to the exact path** 

```
docker run -d \
  --name postgres18-db \
  -e POSTGRES_DB=order \
  -e POSTGRES_USER=docker \
  -e POSTGRES_PASSWORD=docker \
  -e PGPORT=5432 \
  -e DB_HOST=127.0.0.1 \
  -p 127.0.0.1:5432:5432 \
  -v pg18_data:/var/lib/postgresql/18/docker \
  postgres:18
```


## 2. Prepopulate the database in code

Updated prepopulated function

```Go
func prepopulate(dbConn *gorm.DB) error {
	// check if prepopulate has already run once
	var exists bool
	err := dbConn.Model(&model.Drink{}).
		Select("count(*) > 0").
		Find(&exists).
		Error
	if err != nil {
		return err
	}
	if exists {
		// don't prepopulate if has already run
		return nil
	}

	return dbConn.Transaction(func(tx *gorm.DB) error {
		// Create drinks
		drinks := []model.Drink{
			{Name: "Red Bull", Price: 2.25, Description: "One can"},
			{Name: "Apple Juice", Price: 3.50, Description: "0.5 l"},
			{Name: "Beer", Price: 4.10, Description: "0.5 l"},
			{Name: "Water", Price: 1.20, Description: "0.3 l"},
		}
		if err := tx.Create(&drinks).Error; err != nil {
			return err
		}

		// Create orders
		orders := []model.Order{
			{
				DrinkID: drinks[0].ID,
				Drink:   drinks[0],
				Amount:  2,
			},
			{
				DrinkID: drinks[1].ID,
				Drink:   drinks[1],
				Amount:  1,
			},
			{
				DrinkID: drinks[2].ID,
				Drink:   drinks[2],
				Amount:  5,
			},
			{
				DrinkID: drinks[3].ID,
				Drink:   drinks[3],
				Amount:  1,
			},
			{
				DrinkID: drinks[0].ID,
				Drink:   drinks[0],
				Amount:  4,
			},
			{
				DrinkID: drinks[3].ID,
				Drink:   drinks[3],
				Amount:  6,
			},
		}
		if err := tx.Create(&orders).Error; err != nil {
			return err
		}

		return nil
	})
	// GORM documentation can be found here: https://gorm.io/docs/index.html
}
```

## 3. Create multi-stage Dockerfile

```Dockerfile
# first build with go image
FROM golang:1.27 AS builder

WORKDIR /app
COPY . .

# Run build script
RUN chmod +x scripts/build-application.sh && ./scripts/build-application.sh

# End builder stage


FROM alpine:latest
WORKDIR /app
# copy the compiled binary from the builder stage
COPY --from=builder /app/ordersystem /app/ordersystem

CMD ["/app/ordersystem"]
```

## 4. Build and run Orderservice container

```
docker build -t orderservice .

docker run -d \
  --name orderservice \
  --network host \
  --env-file debug.env \
  orderservice
```

### Checking

```
docker images orderservice
docker ps
```

```
IMAGE                 ID             DISK USAGE   CONTENT SIZE   EXTRA
orderservice:latest   f209b6da8a86       63.9MB           20MB    U   
CONTAINER ID   IMAGE         COMMAND                  CREATED       STATUS       PORTS                      NAMES
eeadec43b721   postgres:18   "docker-entrypoint.s…"   2 hours ago   Up 2 hours   127.0.0.1:5432->5432/tcp   postgres18-db
```


### Logs

```
docker logs orderservice

2026/12/10 20:17:28 INFO Order System starting
2026/12/10 20:17:28 INFO Connecting to database
2026/12/10 20:17:29 INFO ⚡⚡⚡ Order System is up and running ⚡⚡⚡
```


```
docker exec -it postgres18-db psql -U docker -d order -c "SELECT * FROM drinks;" -c "SELECT * FROM orders;"
 id |          created_at          |          updated_at          | deleted_at |    name     |       price        | description 
----+------------------------------+------------------------------+------------+-------------+--------------------+-------------
  1 | 2026-12-10 20:17:29.06174+00 | 2026-12-10 20:17:29.06174+00 |            | Red Bull    |               2.25 | One can
  2 | 2026-12-10 20:17:29.06174+00 | 2026-12-10 20:17:29.06174+00 |            | Apple Juice |                3.5 | 0.5 l
  3 | 2026-12-10 20:17:29.06174+00 | 2026-12-10 20:17:29.06174+00 |            | Beer        |  4.099999904632568 | 0.5 l
  4 | 2026-12-10 20:17:29.06174+00 | 2026-12-10 20:17:29.06174+00 |            | Water       | 1.2000000476837158 | 0.3 l
(4 rows)

 id |          created_at           |          updated_at           | deleted_at | amount | drink_id 
----+-------------------------------+-------------------------------+------------+--------+----------
  1 | 2026-12-10 20:17:29.065106+00 | 2026-12-10 20:17:29.065106+00 |            |      2 |        1
  2 | 2026-12-10 20:17:29.065106+00 | 2026-12-10 20:17:29.065106+00 |            |      1 |        2
  3 | 2026-12-10 20:17:29.065106+00 | 2026-12-10 20:17:29.065106+00 |            |      5 |        3
  4 | 2026-12-10 20:17:29.065106+00 | 2026-12-10 20:17:29.065106+00 |            |      1 |        4
  5 | 2026-12-10 20:17:29.065106+00 | 2026-12-10 20:17:29.065106+00 |            |      4 |        1
  6 | 2026-12-10 20:17:29.065106+00 | 2026-12-10 20:17:29.065106+00 |            |      6 |        4
```

The final script is: **start-all.sh**
> **Part of the [QorVertex live demo](https://qorvertex.com).** A small sample application that shows one part of Larkspan Outfitters, a fictional retailer whose repositories span two generations of technology, coupled through shared databases, message queues and API contracts. It is intentionally minimal and not production code.

# platform-deploy

> **Larkspan Outfitters is a fictional company.** This repository is sample code
> written for the QorVertex demo; the business, its people and its data are invented.

How Larkspan runs its software. Owned by the platform team; every other
repository builds an image, and this one says where each image runs and what
it is wired to.

| | generation | runs where |
|---|---|---|
| `compose/docker-compose.new.yml` | 2023 platform | integration environment and laptops |
| `compose/docker-compose.legacy.yml` | ERP (2009) + the acquired warehouse and partner portal | integration environment |
| `helm/` | 2023 platform | production Kubernetes, one release per environment |
| `k8s/` | 2023 platform's data stores and ingress | production Kubernetes (Kustomize) |

The two compose files share one Docker network, `larkspan`, because the
generations talk to each other: `order-events-bridge` republishes the ERP's JMS
orders on Kafka, inventory-service reads the ERP's SQL Server, and the warehouse
takes fulfilment work from RabbitMQ and asks order-service about orders.

Images are `registry.larkspan.example/<service>`, one per service repository.

## Not in a container

- **store-admin** (ASP.NET MVC 5) runs on IIS on a Windows server, beside the
  ERP's WildFly. Its deployment is the IIS site in its own `Web.config`.
- **support-assistant** is an MCP server over stdio: the support team's
  assistant host starts it, so there is nothing to deploy here.
- **commerce-db** in production is managed PostgreSQL; `k8s/infra/commerce-db.yaml`
  points the `commerce-db` name at it. Its schema changes only through that
  repository's Flyway migrations (compose runs them as `commerce-migrate`).

## Run it locally

Check out the commerce and ERP database repositories beside this one, as
`../larkspan-commerce-db` and `../larkspan-erp-db` (compose mounts their migrations), then:

```sh
docker network create larkspan
cp .env.example .env        # fill in every password; compose refuses a blank one
docker compose -f compose/docker-compose.new.yml --env-file .env up -d
docker compose -f compose/docker-compose.legacy.yml --env-file .env up -d
```

The storefront is on http://localhost:8080, reporting on :8081, the ERP's SOAP
service on :8180, the warehouse on :8182 and the partner portal on :8183.

## Production

```sh
kubectl apply -k k8s
for c in helm/charts/*/; do helm dependency build "$c"; done
helm dependency build helm/larkspan
helm upgrade --install larkspan helm/larkspan -n larkspan \
  -f helm/larkspan/values-prod.yaml --set order-service.image.tag=<sha> ...
```

Kafka and RabbitMQ come from the Strimzi and RabbitMQ Cluster operators, which
the platform team installs cluster-wide. Each service reads its passwords from a
Secret named after it, created by the platform team, never committed.

## Checking a change

```sh
scripts/validate.sh
```

parses and interpolates both compose files, lints and renders the Helm charts,
and validates every rendered object and every `k8s/` manifest against the
Kubernetes 1.30 schemas (the operators' resources against their CRDs). It
starts nothing.

**None of this has been brought up.** The validation above is what has been
run. The estate needs SQL Server, WildFly and two operators, and was never
started as a whole.

## License

MIT

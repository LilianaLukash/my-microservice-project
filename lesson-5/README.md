# Lesson 5. IaC. Terraform

Домашнє завдання курсу **GoIT DevOps CI/CD**, тема 5: Infrastructure as Code за допомогою Terraform.

Проєкт створює базову AWS-інфраструктуру в регіоні `us-west-2`:

- віддалене зберігання Terraform state в S3 і блокування через DynamoDB;
- VPC з публічними та приватними підмережами, Internet Gateway і NAT Gateway;
- ECR-репозиторій для Docker-образів.

## Структура каталогу `lesson-5/`

```
lesson-5/
├── main.tf
├── backend.tf
├── outputs.tf
├── modules/
│   ├── s3-backend/
│   │   ├── s3.tf
│   │   ├── dynamodb.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── vpc/
│   │   ├── vpc.tf
│   │   ├── routes.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── ecr/
│       ├── ecr.tf
│       ├── variables.tf
│       └── outputs.tf
└── README.md
```

Кореневі файли:

- `main.tf` — версія Terraform, AWS provider (`hashicorp/aws` `~> 5.0`, регіон `us-west-2`) і підключення трьох модулів.
- `backend.tf` — конфігурація remote backend: state зберігається в S3, блокування — у DynamoDB.
- `outputs.tf` — вихідні значення всіх модулів: URL/ім’я S3-бакета, ім’я DynamoDB-таблиці, VPC ID, ID публічних і приватних підмереж, ID Internet Gateway, ID NAT Gateway та URL ECR-репозиторію.

## Модулі

### `modules/s3-backend`

Створює інфраструктуру для remote state:

- S3-бакет `liliana-lukash-terraform-state-lesson-5` з увімкненим versioning, шифруванням AES256 і повним блокуванням публічного доступу;
- `force_destroy = true`, щоб `terraform destroy` міг видалити бакет разом із об’єктами під час прибирання після домашки;
- DynamoDB-таблицю `terraform-locks` з ключем `LockID` і режимом `PAY_PER_REQUEST`.

Змінні: `bucket_name`, `table_name`.

### `modules/vpc`

Створює мережу `lesson-5-vpc` (`10.0.0.0/16`):

- 3 публічні підмережі (`10.0.1.0/24`, `10.0.2.0/24`, `10.0.3.0/24`) у зонах `us-west-2a`, `us-west-2b`, `us-west-2c` з `map_public_ip_on_launch = true`;
- 3 приватні підмережі (`10.0.4.0/24`, `10.0.5.0/24`, `10.0.6.0/24`) у тих самих зонах;
- Internet Gateway для публічного трафіку;
- Elastic IP і один NAT Gateway у першій публічній підмережі для вихідного трафіку з приватних підмереж;
- окремі route tables: публічна веде `0.0.0.0/0` на Internet Gateway, приватна — на NAT Gateway.

Змінні: `vpc_cidr_block`, `public_subnets`, `private_subnets`, `availability_zones`, `vpc_name`.

### `modules/ecr`

Створює ECR-репозиторій `lesson-5-ecr`:

- `image_tag_mutability = "MUTABLE"`;
- сканування образів під час push (`scan_on_push = true`);
- `force_delete = true` для зручного видалення репозиторію разом із образами;
- політику репозиторію, яка дозволяє root-користувачу поточного AWS-акаунта pull і push образів.

Змінні: `ecr_name`, `scan_on_push` (за замовчуванням `true`).

## Перший запуск і S3 backend (bootstrap)

Бакет і таблиця блокувань створюються **цим самим** Terraform-проєктом, але `backend.tf` уже вказує на S3. Під час першого запуску цих ресурсів ще немає, тому state спочатку зберігають локально, а потім переносять у S3.

1. Тимчасово приберіть або перейменуйте `backend.tf` (або виконайте `terraform init -backend=false` лише для перевірки конфігурації).
2. Створіть бакет і DynamoDB-таблицю:

```bash
cd lesson-5
terraform init
terraform apply
```

3. Поверніть `backend.tf` на місце і перенесіть state у S3:

```bash
terraform init -migrate-state
```

Після міграції наступні `plan` / `apply` / `destroy` уже працюють із remote state.

**Увага:** `terraform destroy` видаляє не лише VPC і ECR, а й S3-бакет state та DynamoDB-таблицю блокувань. Після тестування завжди виконуйте `terraform destroy`, щоб не залишати платні ресурси в AWS (NAT Gateway, Elastic IP тощо).

## Команди Terraform

Переконайтеся, що AWS credentials налаштовані для регіону `us-west-2`.

Ініціалізація провайдерів і backend:

```bash
cd lesson-5
terraform init
```

Перегляд плану змін без застосування:

```bash
terraform plan
```

Створення інфраструктури:

```bash
terraform apply
```

Видалення всіх ресурсів після перевірки:

```bash
terraform destroy
```

Перевірка форматування та синтаксису без звернення до AWS backend:

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

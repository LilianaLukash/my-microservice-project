# Lesson 8-9. Вивчення ArgoCD + CD

Домашнє завдання курсу **GoIT DevOps CI/CD**, тема 9: вивчення ArgoCD і побудова повного CI/CD pipeline.

Проєкт створює AWS-інфраструктуру в регіоні `us-west-2` і розгортає Django-застосунок з Lesson 4 в Amazon EKS за допомогою Jenkins (CI) та Argo CD (CD):

- віддалене зберігання Terraform state в S3 і блокування через DynamoDB;
- VPC з публічними та приватними підмережами, Internet Gateway, NAT Gateway і тегами Kubernetes для `LoadBalancer`;
- ECR-репозиторій для Docker-образів;
- кластер EKS з managed node group, OIDC provider і аддоном `aws-ebs-csi-driver` (IRSA) для PersistentVolume;
- Jenkins у кластері (Helm) з Kaniko/Git агентами та pipeline job;
- Argo CD у кластері (Helm) з автоматичною синхронізацією Helm chart `django-app`.

## Архітектура CI/CD

```mermaid
flowchart LR
  Dev[Developer] -->|git push| GitHub[GitHub repository]
  GitHub -->|SCM poll / manual build| Jenkins[Jenkins on EKS]
  Jenkins -->|Kaniko build and push| ECR[Amazon ECR]
  Jenkins -->|Git commit image.tag| GitHub
  GitHub -->|watch charts/django-app| ArgoCD[Argo CD]
  ArgoCD -->|Helm sync| EKS[EKS namespace django-app]
  ECR -->|pull image| EKS
```

Потік змін:

1. Розробник пушить код у GitHub (`Dockerfile`, Django-застосунок, `Jenkinsfile`, Helm chart).
2. Jenkins запускає declarative pipeline на Kubernetes-агенті з контейнерами `kaniko` (`gcr.io/kaniko-project/executor:debug`) і `git` (`alpine/git`).
3. Kaniko збирає Docker-образ і пушить його в Amazon ECR з тегами `${BUILD_NUMBER}` і `latest`.
4. Контейнер `git` оновлює `image.tag` (і `image.repository`) у `charts/django-app/values.yaml`, комітить зміну і пушить її в гілку `main` з credentials `github-credentials`.
5. Argo CD відстежує `charts/django-app` у `main`, автоматично синхронізує Helm-реліз у namespace `django-app` (`prune: true`, `selfHeal: true`, `CreateNamespace=true`).
6. Поди Django стартують з нового образу з ECR.

Jenkins відповідає за CI (збірка і запис бажаного стану в Git). Argo CD відповідає за CD (GitOps: кластер приводиться до стану Git).

## Структура проєкту

Файли домашнього завдання розташовані в корені гілки `lesson-8-9`:

```
.
├── main.tf
├── backend.tf
├── outputs.tf
├── variables.tf
├── Jenkinsfile
├── README.md
├── .gitignore
├── Dockerfile
├── entrypoint.sh
├── requirements.txt
├── manage.py
├── config/
├── core/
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
│   ├── ecr/
│   │   ├── ecr.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── eks/
│   │   ├── eks.tf
│   │   ├── aws_ebs_csi_driver.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── jenkins/
│   │   ├── jenkins.tf
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   ├── values.yaml
│   │   └── outputs.tf
│   └── argo_cd/
│       ├── argo_cd.tf
│       ├── variables.tf
│       ├── providers.tf
│       ├── values.yaml
│       ├── outputs.tf
│       └── charts/
│           ├── Chart.yaml
│           ├── values.yaml
│           └── templates/
│               ├── application.yaml
│               └── repository.yaml
└── charts/
    └── django-app/
        ├── Chart.yaml
        ├── values.yaml
        └── templates/
            ├── deployment.yaml
            ├── service.yaml
            ├── configmap.yaml
            └── hpa.yaml
```

Кореневі файли Terraform:

- `main.tf` — AWS, Kubernetes і Helm providers. Kubernetes/Helm беруть `cluster_endpoint`, `cluster_certificate_authority_data` з `module.eks` і токен з `data.aws_eks_cluster_auth.this`. Підключаються модулі `s3_backend`, `vpc`, `ecr`, `eks`, `jenkins` і `argo_cd`. Для `jenkins` і `argo_cd` явно передаються `providers`, щоб `terraform validate` працював коректно.
- `backend.tf` — remote backend: S3 `liliana-lukash-terraform-state-lesson-8-9`, ключ `lesson-8-9/terraform.tfstate`, DynamoDB `terraform-locks`, `encrypt = true`.
- `outputs.tf` — S3, DynamoDB, VPC, ECR URL, ім’я та endpoint EKS, команди доступу до Jenkins і Argo CD.
- `variables.tf` — облікові дані Jenkins (пароль позначено як `sensitive`) і URL GitHub-репозиторію.

## Модулі Terraform

### `modules/s3-backend`

S3-бакет `liliana-lukash-terraform-state-lesson-8-9` з versioning, шифруванням AES256 і блокуванням публічного доступу; DynamoDB-таблиця `terraform-locks`.

### `modules/vpc`

Мережа `lesson-8-9-vpc` (`10.0.0.0/16`) з трьома публічними і трьома приватними підмережами, IGW, NAT Gateway і тегами Kubernetes для LoadBalancer.

### `modules/ecr`

Репозиторій `lesson-8-9-ecr` зі скануванням образів під час push.

### `modules/eks`

Кластер `lesson-8-9-eks` і node group `lesson-8-9-nodes`. Файл `aws_ebs_csi_driver.tf` створює:

- `aws_iam_openid_connect_provider` для IRSA;
- IAM-роль з політикою `AmazonEBSCSIDriverPolicy` для `system:serviceaccount:kube-system:ebs-csi-controller-sa`;
- EKS addon `aws-ebs-csi-driver`, щоб PVC (зокрема Jenkins) отримували томи EBS автоматично.

До IAM-ролі worker nodes додано `AmazonEC2ContainerRegistryPowerUser`, щоб Kaniko міг пушити образи в ECR.

### `modules/jenkins`

- `providers.tf` — `required_providers` для `kubernetes` і `helm` без локальної конфігурації провайдерів;
- namespace `jenkins`;
- StorageClass `gp3` на базі EBS CSI;
- Helm release `jenkins` з `https://charts.jenkins.io`;
- `values.yaml` — Service `LoadBalancer`, persistence на `gp3`, JCasC: Kubernetes cloud з pod template (`kaniko` + `git`) і pipeline job `django-app-ci` для `https://github.com/LilianaLukash/my-microservice-project.git`.

### `modules/argo_cd`

- namespace `argocd`;
- Helm release `argo-cd` з `https://argoproj.github.io/argo-helm`, Service `LoadBalancer`, `server.insecure=true` для демо-доступу HTTP;
- другий Helm release `argocd-apps` з локального chart `./charts`, який реєструє Git-репозиторій і Argo CD `Application`.

Chart `modules/argo_cd/charts`:

- `repository.yaml` — Secret з label `argocd.argoproj.io/secret-type: repository`;
- `application.yaml` — `Application` `django-app`, path `charts/django-app`, `targetRevision: main`, namespace `django-app`, automated sync (`prune`, `selfHeal`) і `CreateNamespace=true`.

## Helm chart `charts/django-app`

Chart з Lesson 7, адаптований для GitOps:

- Deployment, Service `LoadBalancer` (`80` → `8000`), ConfigMap і HPA;
- `image.repository` / `image.tag` оновлює Jenkins після успішної збірки;
- Argo CD синхронізує chart у namespace `django-app`.

Для повної готовності подів PostgreSQL має бути доступний за значеннями ConfigMap (`POSTGRES_HOST=db`). Для HPA потрібен Metrics Server.

## Перший запуск і S3 backend (bootstrap)

Бакет і таблиця блокувань створюються цим самим Terraform-проєктом, але `backend.tf` уже вказує на S3. Під час першого запуску цих ресурсів ще немає.

1. Для перевірки конфігурації без remote state:

```bash
terraform init -backend=false
terraform validate
```

2. Створіть бакет і DynamoDB разом з іншою інфраструктурою. Тимчасово приберіть або перейменуйте `backend.tf`, виконайте `terraform init` і `terraform apply`.
3. Поверніть `backend.tf` і перенесіть state у S3:

```bash
terraform init -migrate-state
```

## 1. Terraform

Переконайтеся, що AWS credentials налаштовані для регіону `us-west-2`.

```bash
terraform init
terraform plan
terraform apply
```

Після `apply`:

```bash
terraform output
terraform output -raw ecr_repository_url
terraform output -raw kubeconfig_command
```

Перевірка форматування та синтаксису без звернення до AWS backend:

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

Підключення `kubectl`:

```bash
aws eks update-kubeconfig --region us-west-2 --name lesson-8-9-eks
```

Або:

```bash
$(terraform output -raw kubeconfig_command)
kubectl get nodes
kubectl get storageclass
```

## 2. Jenkins

Дочекайтеся адреси LoadBalancer і отримайте URL та пароль адміністратора:

```bash
terraform output -raw jenkins_url_command
terraform output -raw jenkins_admin_password_command

echo "http://$(terraform output -raw jenkins_url_command):8080"
terraform output -raw jenkins_admin_password_command; echo
```

Увійдіть як `admin` (або значення `jenkins_admin_user`).

### Git credentials для GitOps

Pipeline пушить оновлений `values.yaml` у `main` з Jenkins credentials id `github-credentials`:

1. Створіть GitHub Personal Access Token з правом запису в репозиторій.
2. Jenkins → Manage Jenkins → Credentials → Add Credentials.
3. Kind: **Username with password**.
4. Username: ваш GitHub username.
5. Password: PAT.
6. ID: `github-credentials`.

Job `django-app-ci` створюється автоматично через JCasC і читає `Jenkinsfile` з гілки `lesson-8-9`.

Запуск pipeline:

1. Відкрийте job `django-app-ci`.
2. Натисніть **Build Now**.
3. Перевірте stages: Checkout → Build and push to ECR → Update `image.tag` → Commit and push to `main`.
4. В ECR має з’явитися образ з тегом номера збірки:

```bash
aws ecr list-images --repository-name lesson-8-9-ecr --region us-west-2
```

Kaniko використовує IAM-роль worker nodes для автентифікації в ECR.

## 3. Argo CD

```bash
terraform output -raw argocd_url_command
terraform output -raw argocd_admin_password_command

echo "http://$(terraform output -raw argocd_url_command)"
terraform output -raw argocd_admin_password_command; echo
```

Увійдіть як `admin` з початковим паролем із secret `argocd-initial-admin-secret`.

Перевірка синхронізації:

```bash
kubectl get applications -n argocd
kubectl get pods,svc,hpa -n django-app
kubectl get secret -n argocd -l argocd.argoproj.io/secret-type=repository
```

В UI Argo CD застосунок `django-app` має бути `Synced` і `Healthy` після того, як chart `charts/django-app` доступний у гілці `main`. Після успішного Jenkins build Argo CD підхоплює новий `image.tag` і оновлює Deployment.

Зовнішня адреса Django:

```bash
kubectl get svc -n django-app
```

Відкрийте `http://<EXTERNAL-IP>/`.

Для HPA:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

Локальна перевірка Helm charts без кластера:

```bash
helm lint ./charts/django-app
helm template django-app ./charts/django-app
helm lint ./modules/argo_cd/charts
helm template argocd-apps ./modules/argo_cd/charts
```

## 4. Прибирання ресурсів

Спочатку дочекайтеся видалення LoadBalancer-сервісів Jenkins, Argo CD і django-app (або видаліть Helm-релізи), потім знищіть інфраструктуру:

```bash
kubectl delete svc --all -n jenkins --ignore-not-found
kubectl delete svc --all -n argocd --ignore-not-found
kubectl delete svc --all -n django-app --ignore-not-found
terraform destroy
```

**Увага щодо вартості AWS:** EKS control plane, worker nodes (`t3.medium`), NAT Gateway, Elastic IP, EBS-томи і LoadBalancer є платними ресурсами. `terraform destroy` видаляє не лише VPC, ECR, EKS, Jenkins і Argo CD, а й **S3-бакет state** та **DynamoDB-таблицю блокувань**. Після перевірки завжди виконуйте `terraform destroy`, щоб не залишати платні ресурси в AWS.

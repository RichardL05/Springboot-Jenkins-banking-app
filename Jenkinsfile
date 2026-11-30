// Banking demo pipeline. One Jenkinsfile, 12 stages.
// Terraform plan runs on every push. Approval, apply and Ansible run only when the plan finds changes
// (the first run, or after someone edits infra/).
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 90, unit: 'MINUTES')
    }

    environment {
        AWS_REGION         = 'ap-south-1'
        AWS_DEFAULT_REGION = 'ap-south-1'
        ECR_REPO           = 'banking-demo'
        TF_IN_AUTOMATION   = 'true'
        NOTIFY_EMAIL       = 'richardrd8682@gmail.com'   // where success/failure emails go
        INFRA_CHANGES      = 'false'
        ALB_DNS            = 'not created yet'
        // Optional: pin the monitoring chart, for example '--version 75.0.0'. Empty means latest.
        MONITORING_CHART_VERSION_FLAG = ''
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                script {
                    env.IMAGE_TAG = sh(script: 'git rev-parse --short=7 HEAD', returnStdout: true).trim()
                    def account = sh(script: 'aws sts get-caller-identity --query Account --output text', returnStdout: true).trim()
                    env.ECR_REGISTRY = "${account}.dkr.ecr.${env.AWS_REGION}.amazonaws.com"
                    env.IMAGE = "${env.ECR_REGISTRY}/${env.ECR_REPO}:${env.IMAGE_TAG}"
                }
                echo "Commit ${env.IMAGE_TAG}, image ${env.IMAGE}"
            }
        }

        stage('Maven build and tests') {
            steps {
                sh 'mvn -B clean verify'
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'target/surefire-reports/*.xml'
                }
            }
        }

        stage('SonarQube quality gate') {
            steps {
                // 'sonarqube' is the server name you give in Manage Jenkins > System > SonarQube servers
                withSonarQubeEnv('sonarqube') {
                    sh 'mvn -B org.sonarsource.scanner.maven:sonar-maven-plugin:sonar -Dsonar.projectKey=banking-demo'
                }
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Docker build and Trivy') {
            steps {
                sh 'docker build -t ${IMAGE} .'
                sh 'trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed --no-progress ${IMAGE}'
            }
        }

        stage('Terraform plan') {
            steps {
                dir('infra') {
                    sh 'terraform init -input=false -backend-config=backend.hcl'
                    script {
                        def rc = sh(script: 'terraform plan -input=false -detailed-exitcode -out=tfplan', returnStatus: true)
                        if (rc == 1) {
                            error 'terraform plan failed'
                        }
                        env.INFRA_CHANGES = (rc == 2) ? 'true' : 'false'
                    }
                }
                echo "Infrastructure changes found: ${env.INFRA_CHANGES}"
            }
        }

        stage('Manual approval') {
            when { expression { env.INFRA_CHANGES == 'true' } }
            steps {
                dir('infra') {
                    sh 'terraform show -no-color tfplan'
                }
                timeout(time: 60, unit: 'MINUTES') {
                    input message: 'Apply this Terraform plan? Read it in the console log above.', ok: 'Proceed'
                }
            }
        }

        stage('Terraform apply') {
            when { expression { env.INFRA_CHANGES == 'true' } }
            steps {
                dir('infra') {
                    sh 'terraform apply -input=false tfplan'
                }
            }
        }

        stage('Ansible kubeadm') {
            // Runs when infra changed, and also when there is no kubeconfig yet (for example when a
            // previous run applied Terraform and then failed before the cluster was built).
            when {
                expression {
                    env.INFRA_CHANGES == 'true' || sh(script: 'test -f $HOME/.kube/config', returnStatus: true) != 0
                }
            }
            steps {
                dir('ansible') {
                    sh 'ansible-playbook k8s-cluster.yml'
                }
            }
        }

        stage('Push image to ECR') {
            steps {
                // The build server logs in with ci-server-role. No access keys are stored anywhere.
                sh 'aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REGISTRY}'
                sh 'docker push ${IMAGE}'
            }
        }

        stage('Deploy to Kubernetes (Helm)') {
            steps {
                sh 'kubectl get nodes'
                // Refresh the registry login so the nodes can pull from ECR (token lasts 12 hours)
                sh '''
                    set +x
                    kubectl create secret docker-registry ecr-pull \
                      --docker-server=${ECR_REGISTRY} \
                      --docker-username=AWS \
                      --docker-password="$(aws ecr get-login-password --region ${AWS_REGION})" \
                      --dry-run=client -o yaml | kubectl apply -f -
                '''
                withCredentials([string(credentialsId: 'banking-demo-password', variable: 'DEMO_PASSWORD')]) {
                    sh '''
                        helm upgrade --install banking-demo ./chart \
                          --set image.repository=${ECR_REGISTRY}/${ECR_REPO} \
                          --set image.tag=${IMAGE_TAG} \
                          --set-string demoPassword="${DEMO_PASSWORD}" \
                          --wait --timeout 5m
                    '''
                }
                sh 'kubectl get pods -l app.kubernetes.io/name=banking-demo'
            }
        }

        stage('Helm monitoring') {
            steps {
                withCredentials([string(credentialsId: 'grafana-admin-password', variable: 'GRAFANA_PASSWORD')]) {
                    sh '''
                        helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
                        helm repo update
                        helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
                          ${MONITORING_CHART_VERSION_FLAG} \
                          --namespace monitoring --create-namespace \
                          -f monitoring/values.yaml \
                          --set-string grafana.adminPassword="${GRAFANA_PASSWORD}" \
                          --wait --timeout 10m
                    '''
                }
            }
        }

        stage('Smoke test') {
            steps {
                script {
                    env.ALB_DNS = sh(script: 'cd infra && terraform output -raw alb_dns_name', returnStdout: true).trim()
                }
                // The ALB needs a minute or two to see the new pod as healthy, so retry for about 5 minutes
                sh 'curl -fsS --retry 20 --retry-delay 15 --retry-all-errors http://${ALB_DNS}/actuator/health'
            }
        }
    }

    post {
        success {
            emailext to: "${env.NOTIFY_EMAIL}",
                subject: "[SUCCESS] banking-demo #${env.BUILD_NUMBER}",
                body: """Result: SUCCESS
Commit: ${env.IMAGE_TAG}
Infrastructure stages: ${env.INFRA_CHANGES == 'true' ? 'ran' : 'skipped, no changes'}
App: http://${env.ALB_DNS}
Grafana: http://${env.ALB_DNS}:3000
Build: ${env.BUILD_URL}"""
        }
        failure {
            emailext to: "${env.NOTIFY_EMAIL}",
                subject: "[FAILED] banking-demo #${env.BUILD_NUMBER}",
                body: """Result: FAILED
Commit: ${env.IMAGE_TAG}
Open the console output to see which stage failed:
${env.BUILD_URL}console"""
        }
        always {
            sh 'docker image prune -f || true'
        }
    }
}

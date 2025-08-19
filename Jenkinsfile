pipeline {
  agent any

  parameters {
    choice(name: 'ACTION', choices: ['plan-apply','destroy'], description: 'What to do')
    string(name: 'AWS_REGION', defaultValue: 'ap-south-1', description: 'AWS region')
    string(name: 'KEY_NAME', defaultValue: 'remote', description: 'Existing EC2 Key Pair name')
    string(name: 'INSTANCE_TYPE', defaultValue: 't2.micro', description: 'EC2 instance type')
    string(name: 'ALLOWED_CIDR', defaultValue: '0.0.0.0/0', description: 'CIDR for SSH/HTTP (demo)')
    string(name: 'AMI_ID', defaultValue: '', description: 'Optional explicit AMI ID (leave blank to auto-pick Ubuntu)')
    choice(name: 'REMOTE_USER', choices: ['ubuntu','ec2-user'], description: 'AMI default SSH user')
    string(name: 'APP_IMAGE', defaultValue: 'nginxdemos/hello', description: 'Docker image to run on host')
  }

  environment {
    TF_IN_AUTOMATION = 'true'
    TF_INPUT = '0'
  }

  options {
    timestamps()
    buildDiscarder(logRotator(numToKeepStr: '25'))
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Terraform Init') {
      steps {
        dir('terraform') {
          script {
            withEnv(["AWS_REGION=${params.AWS_REGION}"]) {
              withCredentials([[$class: 'AmazonWebServicesCredentialsBinding', credentialsId: 'aws-creds']]) {
                sh 'terraform init -no-color'
              }
            }
          }
        }
      }
    }

    stage('Terraform Plan/Apply or Destroy') {
      steps {
        dir('terraform') {
          script {
            withEnv(["AWS_REGION=${params.AWS_REGION}"]) {
              withCredentials([[$class: 'AmazonWebServicesCredentialsBinding', credentialsId: 'aws-creds']]) {

                if (params.ACTION == 'destroy') {
                  sh """
                    terraform destroy -auto-approve -no-color \
                      -var region=${params.AWS_REGION} \
                      -var key_name=${params.KEY_NAME} \
                      -var instance_type=${params.INSTANCE_TYPE} \
                      -var allowed_cidr=${params.ALLOWED_CIDR} \
                      -var ami_id='${params.AMI_ID}'
                  """
                  currentBuild.description = "Destroyed infra in ${params.AWS_REGION}"
                } else {
                  sh """
                    terraform plan -out=tfplan -no-color \
                      -var region=${params.AWS_REGION} \
                      -var key_name=${params.KEY_NAME} \
                      -var instance_type=${params.INSTANCE_TYPE} \
                      -var allowed_cidr=${params.ALLOWED_CIDR} \
                      -var ami_id='${params.AMI_ID}'
                  """
                  input message: "Apply Terraform changes?"
                  sh "terraform apply -no-color -auto-approve tfplan"
                }

              }
            }
          }
        }
      }
    }

    stage('Fetch EC2 IP') {
      when { expression { params.ACTION == 'plan-apply' } }
      steps {
        dir('terraform') {
          script {
            env.EC2_IP = sh(returnStdout: true, script: "terraform output -raw public_ip").trim()
            echo "EC2 public IP: ${env.EC2_IP}"
            currentBuild.description = "EC2: ${env.EC2_IP}"
          }
        }
      }
    }

    stage('Wait for SSH') {
      when { expression { params.ACTION == 'plan-apply' } }
      steps {
        script {
          sh """
            for i in {1..30}; do
              nc -z -w3 ${EC2_IP} 22 && echo 'SSH is up' && exit 0
              echo 'Waiting for SSH...'; sleep 5
            done
            echo 'SSH did not come up in time'; exit 1
          """
        }
      }
    }

    stage('Run Ansible') {
      when { expression { params.ACTION == 'plan-apply' } }
      steps {
        dir('ansible') {
          script {
            writeFile file: 'inventory.ini', text: "[web]\n${env.EC2_IP}\n"
            writeFile file: 'group_vars/all.yml', text: "app_image: \"${params.APP_IMAGE}\"\n"

            withEnv(["ANSIBLE_HOST_KEY_CHECKING=False"]) {
              sshagent(credentials: ['remote-ec2-ssh']) {
                sh """
                  ansible -i inventory.ini web -m ping -u ${params.REMOTE_USER}
                  ansible-playbook -i inventory.ini site.yml -u ${params.REMOTE_USER}
                """
              }
            }
          }
        }
      }
    }
  }

  post {
    success { echo " CI/CD-IaC pipeline completed." }
    failure { echo " Pipeline failed – check the stage logs." }
  }
}


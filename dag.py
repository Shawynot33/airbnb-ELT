import os
import logging
import requests
import pandas as pd
import numpy as np
import shutil
from datetime import datetime, timedelta
from psycopg2.extras import execute_values
from airflow import AirflowException
from airflow import DAG
from airflow.models import Variable
from airflow.operators.python_operator import PythonOperator
from airflow.providers.postgres.operators.postgres import PostgresOperator
from airflow.providers.postgres.hooks.postgres import PostgresHook

#########################################################
#
#   DAG Settings
#
#########################################################

dag_default_args = {
    'owner': 'BDE_AT3',
    'start_date': datetime.now() - timedelta(days=2+4),
    'email': [],
    'email_on_failure': True,
    'email_on_retry': False,
    'retries': 2,
    'retry_delay': timedelta(minutes=5),
    'depends_on_past': False,
    'wait_for_downstream': False,
}

dag = DAG(
    dag_id='bronze_load_data_4',
    default_args=dag_default_args,
    schedule_interval=None,
    catchup=True,
    max_active_runs=1,
    concurrency=5
)

#########################################################
#
#   Load Environment Variables
#
#########################################################
AIRFLOW_DATA = "/home/airflow/gcs/data"
DIMENSIONS = AIRFLOW_DATA + "/dimensions/"
FACTS = AIRFLOW_DATA + "/facts/"

#########################################################
#
#   Custom Logics for Operator
#
#########################################################

def import_load_nsw_lga_code_func(**kwargs):
    # Setup Postgres connection
    ps_pg_hook = PostgresHook(postgres_conn_id="postgres")
    conn_ps = ps_pg_hook.get_conn()

    # Check if the file exists
    nsw_lga_code_file_path = DIMENSIONS + 'NSW_LGA_CODE.csv'
    if not os.path.exists(nsw_lga_code_file_path):
        logging.info("No category.csv file found.")
        return None

    # Generate dataframe by reading the CSV file
    df = pd.read_csv(nsw_lga_code_file_path)

    if len(df) > 0:
        col_names = ['LGA_CODE', 'LGA_NAME']
        values = df[col_names].to_dict('split')['data']

        cursor = conn_ps.cursor()
        cursor.execute("TRUNCATE TABLE bronze.nsw_lga_code;")

        insert_sql = """
            INSERT INTO bronze.nsw_lga_code(lga_code, lga_name)
            VALUES %s
        """
        execute_values(cursor, insert_sql, values, page_size=len(df))
        conn_ps.commit()

        # Move the processed file to the archive folder
        archive_folder = os.path.join(DIMENSIONS, 'archive')
        if not os.path.exists(archive_folder):
            os.makedirs(archive_folder)
        shutil.move(nsw_lga_code_file_path, os.path.join(archive_folder, 'NSW_LGA_CODE.csv'))
    return None

def import_load_nsw_lga_suburb_func(**kwargs):
    # Setup Postgres connection
    ps_pg_hook = PostgresHook(postgres_conn_id="postgres")
    conn_ps = ps_pg_hook.get_conn()

    # Check if the file exists
    nsw_lga_suburb_file_path = DIMENSIONS + 'NSW_LGA_SUBURB.csv'
    if not os.path.exists(nsw_lga_suburb_file_path):
        logging.info("No NSW_LGA_SUBURB.csv file found.")
        return None

    # Generate dataframe by reading the CSV file
    df = pd.read_csv(nsw_lga_suburb_file_path)

    if len(df) > 0:
        col_names = ['LGA_NAME', 'SUBURB_NAME']
        values = df[col_names].to_dict('split')['data']

        cursor = conn_ps.cursor()
        cursor.execute("TRUNCATE TABLE bronze.nsw_lga_suburb;")

        insert_sql = """
            INSERT INTO bronze.nsw_lga_suburb(lga_name, suburb_name)
            VALUES %s
        """
        execute_values(cursor, insert_sql, values, page_size=len(df))
        conn_ps.commit()

        # Move the processed file to the archive folder
        archive_folder = os.path.join(DIMENSIONS, 'archive')
        if not os.path.exists(archive_folder):
            os.makedirs(archive_folder)
        shutil.move(nsw_lga_suburb_file_path, os.path.join(archive_folder, 'NSW_LGA_SUBURB.csv'))
    return None


def import_load_census_g01_func(**kwargs):
    # Setup Postgres connection
    ps_pg_hook = PostgresHook(postgres_conn_id="postgres")
    conn_ps = ps_pg_hook.get_conn()

    # Check if the file exists
    file_path = DIMENSIONS + '2016Census_G01_NSW_LGA.csv'
    if not os.path.exists(file_path):
        logging.info("No 2016Census_G01_NSW_LGA.csv found.")
        return None

    # Generate dataframe by reading the CSV file
    df = pd.read_csv(file_path)

    if len(df) > 0:
        columns = df.columns.tolist()
        values = df[columns].to_dict('split')['data']

        cursor = conn_ps.cursor()
        cursor.execute("TRUNCATE TABLE bronze.census_g01_lga;")

        insert_sql = f"""
            INSERT INTO bronze.census_g01_lga({', '.join(columns)})
            VALUES %s
        """
        execute_values(cursor, insert_sql, values, page_size=len(df))
        conn_ps.commit()

        # Move the processed file to the archive folder
        archive_folder = os.path.join(DIMENSIONS, 'archive')
        if not os.path.exists(archive_folder):
            os.makedirs(archive_folder)
        shutil.move(file_path, os.path.join(archive_folder, '2016Census_G01_NSW_LGA.csv'))
    return None


def import_load_census_g02_func(**kwargs):
    # Setup Postgres connection
    ps_pg_hook = PostgresHook(postgres_conn_id="postgres")
    conn_ps = ps_pg_hook.get_conn()

    # Check if the file exists
    file_path = DIMENSIONS + '2016Census_G02_NSW_LGA.csv'
    if not os.path.exists(file_path):
        logging.info("No 2016Census_G02_NSW_LGA.csv found.")
        return None

    # Generate dataframe by reading the CSV file
    df = pd.read_csv(file_path)

    if len(df) > 0:
        columns = df.columns.tolist()
        values = df[columns].to_dict('split')['data']

        cursor = conn_ps.cursor()
        cursor.execute("TRUNCATE TABLE bronze.census_g02_lga;")

        insert_sql = f"""
            INSERT INTO bronze.census_g02_lga({', '.join(columns)})
            VALUES %s
        """
        execute_values(cursor, insert_sql, values, page_size=len(df))
        conn_ps.commit()

        # Move the processed file to the archive folder
        archive_folder = os.path.join(DIMENSIONS, 'archive')
        if not os.path.exists(archive_folder):
            os.makedirs(archive_folder)
        shutil.move(file_path, os.path.join(archive_folder, '2016Census_G02_NSW_LGA.csv'))
    return None

def import_load_airbnb_func(**kwargs):

    # Setup Postgres connection
    ps_pg_hook = PostgresHook(postgres_conn_id="postgres")
    conn_ps = ps_pg_hook.get_conn()

    # Get all files with '.csv' extension in the FACTS directory
    filelist = [k for k in os.listdir(FACTS) if '.csv' in k]

    # Check if there are any files to process
    if len(filelist) == 0:
        logging.info("No CSV files found in the FACTS directory.")
        return None  # Exit gracefully if no files are found

    # Generate dataframe by combining all files, reading all columns as string
    df = pd.concat(
        [pd.read_csv(os.path.join(FACTS, fname), dtype=str) for fname in filelist],
        ignore_index=True
    )

    if len(df) > 0:
        columns = df.columns.tolist()
        values = df[columns].to_dict('split')['data']

        cursor = conn_ps.cursor()
        cursor.execute("TRUNCATE TABLE bronze.airbnb_listings;")

        insert_sql = f"""
            INSERT INTO bronze.airbnb_listings({', '.join(columns)})
            VALUES %s
        """
        execute_values(cursor, insert_sql, values, page_size=len(df))
        conn_ps.commit()

        # Move processed files to the archive folder
        archive_folder = os.path.join(FACTS, 'archive')
        if not os.path.exists(archive_folder):
            os.makedirs(archive_folder)

        for fname in filelist:
            shutil.move(os.path.join(FACTS, fname), os.path.join(archive_folder, fname))
    return None

#########################################################
#
#   DAG Operator Setup
#
#########################################################

load_nsw_lga_code_task = PythonOperator(
    task_id='import_load_nsw_lga_code',
    python_callable=import_load_nsw_lga_code_func,
    dag=dag
)

load_nsw_lga_suburb_task = PythonOperator(
    task_id='import_load_nsw_lga_suburb',
    python_callable=import_load_nsw_lga_suburb_func,
    dag=dag
)

load_census_g01_task = PythonOperator(
    task_id='import_load_census_g01',
    python_callable=import_load_census_g01_func,
    dag=dag
)
load_census_g02_task = PythonOperator(
    task_id='import_load_census_g02',
    python_callable=import_load_census_g02_func,
    dag=dag
)

load_airbnb_listings_task = PythonOperator(
    task_id='import_load_airbnb_listings',
    python_callable=import_load_airbnb_func,
    dag=dag
)

[load_nsw_lga_code_task, load_nsw_lga_suburb_task, load_census_g01_task, load_census_g02_task] >> load_airbnb_listings_task
